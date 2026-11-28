// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    /// Seed and start the configured translation providers. Extracted so the
    /// dictionary-first path can defer it until the dictionary misses.
    func startProviderTranslation(
        source: String,
        preservesLineBreaks: Bool,
        languages: (source: String?, target: String),
        providers: [TranslationProvider],
        bypassCache: Bool
    ) {
        var apiSegments: [ProviderSegment] = []
        var aiSegment: ProviderSegment? = nil
        var sawCacheMiss = false
        for provider in providers {
            let id = provider.id
            let cachedEntry = bypassCache ? nil : lookupCache(for: provider, source: source, targetLanguage: languages.target)
            let initialState: SegmentState
            if let entry = cachedEntry {
                initialState = .success(output: entry.output, latencyMs: nil, fromCache: true, cacheInfo: CacheInfo(cachedAt: entry.createdAt, source: entry.source))
            } else {
                initialState = .loading
                sawCacheMiss = true
            }
            let segment = ProviderSegment(
                id: id,
                displayName: provider.displayName,
                modelHint: provider.modelHint,
                state: initialState
            )
            if id.segmentKind == .ai {
                aiSegment = segment
            } else {
                apiSegments.append(segment)
            }
        }

        // Count this as a "new translation" if at least one segment had
        // to actually call a provider. bypassCache (refresh button) always
        // forces a miss so it counts here too.
        if sawCacheMiss {
            services.recordCacheMiss()
        }

        state = .text(TextSegments(
            source: source,
            api: apiSegments,
            ai: aiSegment,
            bothDisabled: false,
            sourceLanguage: languages.source,
            targetLanguage: languages.target,
            preservesLineBreaks: preservesLineBreaks
        ))

        // For each provider that wasn't a cache hit, kick off a Task. Each
        // task updates its own segment in place; tasks are independent so
        // a fast provider lands first even if a slow one is still running.
        for provider in providers {
            let segment = segment(for: provider.id)
            if case .success(_, _, true, _) = segment?.state {
                continue
            }
            let task: Task<Void, Never> = Task { [weak self] in
                guard let self else { return }
                await self.run(provider: provider, source: source, targetLanguage: languages.target)
            }
            activeTextSegmentTasks[provider.id] = task
        }
    }

    /// "Disable" on a collapsed failure row. Persists through the settings
    /// store so the provider stops running, and drops its row from the
    /// tooltip that's currently on screen.
    func disableAPIProvider(_ id: TranslationProviderID) {
        var config = settingsStore.configuration
        guard let index = config.apiProviders.firstIndex(where: { $0.id == id.rawValue }) else { return }
        config.apiProviders[index].enabled = false
        do {
            try settingsStore.save(config)
        } catch {
            AppLogger.log("disable provider \(id.rawValue) failed to save: \(error)")
            return
        }
        consecutiveFailures[id] = 0
        activeTextSegmentTasks.removeValue(forKey: id)?.cancel()
        if case .text(var segments) = state {
            segments.api.removeAll { $0.id == id }
            state = .text(segments)
        }
    }

    /// Swap one visible result to another available provider. The old
    /// provider's in-flight request is cancelled; the replacement is seeded
    /// from cache when possible, otherwise its request starts immediately.
    /// This only changes the current translation — the next translation
    /// goes back to the configured default services.
    func switchProvider(from oldID: TranslationProviderID, to newID: TranslationProviderID) {
        guard oldID != newID,
              case .text(var segments) = state,
              !segments.allSegments.contains(where: { $0.id == newID }) else {
            return
        }

        let target = segments.targetLanguage.isEmpty
            ? resolveLanguages(for: segments.source).target
            : segments.targetLanguage
        guard let provider = makeProvider(for: newID, targetLanguage: target) else { return }

        activeTextSegmentTasks.removeValue(forKey: oldID)?.cancel()
        activeTextSegmentTasks.removeValue(forKey: newID)?.cancel()

        let cached = lookupCache(for: provider, source: segments.source, targetLanguage: target)
        let initialState: SegmentState
        if let entry = cached {
            initialState = .success(
                output: entry.output,
                latencyMs: nil,
                fromCache: true,
                cacheInfo: CacheInfo(cachedAt: entry.createdAt, source: entry.source)
            )
        } else {
            initialState = .loading
        }
        let replacement = ProviderSegment(
            id: newID,
            displayName: provider.displayName,
            modelHint: provider.modelHint,
            state: initialState
        )

        segments.displayOrder = segments.ordered(by: configuration.serviceOrder).map { $0.id == oldID ? newID : $0.id }
        if newID == .ai {
            segments.api.removeAll { $0.id == oldID }
            segments.ai = replacement
        } else if oldID == .ai {
            segments.ai = nil
            segments.api.append(replacement)
        } else if let index = segments.api.firstIndex(where: { $0.id == oldID }) {
            segments.api[index] = replacement
        } else {
            return
        }
        state = .text(segments)

        guard cached == nil else { return }
        services.recordCacheMiss()
        let task: Task<Void, Never> = Task { [weak self] in
            guard let self else { return }
            await self.run(provider: provider, source: segments.source, targetLanguage: target)
        }
        activeTextSegmentTasks[newID] = task
    }

    /// "Call all other enabled services" from a result's switch menu.
    /// Keeps every row already on screen and adds each enabled provider
    /// that isn't displayed yet, using cache when possible. This is still
    /// the same translation, so it doesn't bump `translationGeneration`
    /// (existing collapsed rows stay collapsed).
    func addAllAvailableProviders() {
        guard case .text(let segments) = state else { return }
        let used = Set(segments.allSegments.map(\.id))
        let additions = configuration.availableProviderKinds.filter { !used.contains($0) }
        addProviders(additions)
    }

    /// Append providers to the translation currently on screen. Existing
    /// rows are left untouched — the API fallback relies on this to keep
    /// the failed provider visible as an unreachable result.
    private func addProviders(_ additions: [TranslationProviderID]) {
        guard !additions.isEmpty, case .text(var segments) = state else { return }

        let source = segments.source
        let target = segments.targetLanguage.isEmpty
            ? resolveLanguages(for: source).target
            : segments.targetLanguage

        var pending: [(provider: TranslationProvider, segment: ProviderSegment, cacheHit: Bool)] = []
        for kind in additions {
            guard let provider = makeProvider(for: kind, targetLanguage: target) else { continue }
            let cached = lookupCache(for: provider, source: source, targetLanguage: target)
            let initialState: SegmentState
            if let entry = cached {
                initialState = .success(
                    output: entry.output,
                    latencyMs: nil,
                    fromCache: true,
                    cacheInfo: CacheInfo(cachedAt: entry.createdAt, source: entry.source)
                )
            } else {
                initialState = .loading
            }
            let segment = ProviderSegment(
                id: kind,
                displayName: provider.displayName,
                modelHint: provider.modelHint,
                state: initialState
            )
            pending.append((provider: provider, segment: segment, cacheHit: cached != nil))
        }
        guard !pending.isEmpty else { return }

        segments.displayOrder = segments.ordered(by: configuration.serviceOrder).map(\.id)
            + pending.map(\.segment.id)
        for item in pending {
            if item.segment.id == .ai {
                segments.ai = item.segment
            } else {
                segments.api.append(item.segment)
            }
        }
        state = .text(segments)

        var sawCacheMiss = false
        for item in pending where !item.cacheHit {
            sawCacheMiss = true
            let task: Task<Void, Never> = Task { [weak self] in
                guard let self else { return }
                await self.run(provider: item.provider, source: source, targetLanguage: target)
            }
            activeTextSegmentTasks[item.segment.id] = task
        }
        if sawCacheMiss {
            services.recordCacheMiss()
        }
    }

    /// API fallback: when an enabled API provider cannot be reached and the
    /// user opted in, add every other enabled API provider that isn't on
    /// screen yet. The failed row stays visible — fallback only appends.
    private func fallbackAfterFailure(
        from failedID: TranslationProviderID,
        source: String
    ) {
        guard configuration.apiFallbackEnabled,
              case .text(let segments) = state,
              segments.source == source else {
            return
        }
        let used = Set(segments.allSegments.map(\.id))
        let additions = configuration.enabledAPIProviderKinds.filter {
            $0 != failedID && !used.contains($0)
        }
        guard !additions.isEmpty else { return }
        AppLogger.log(
            "api fallback after \(failedID.rawValue) failure, adding "
            + additions.map(\.rawValue).joined(separator: ",")
        )
        addProviders(additions)
    }

    // MARK: - Provider plumbing

    /// Build the list of providers we should fan out to, honoring the
    /// user's default-service selection on top of the AI/API top-level
    /// toggles. AI is included without a configured model so its segment
    /// can surface a "model not configured" error inline instead of
    /// silently disappearing. API providers come from the user's enabled
    /// list in the order they're defined in settings.
    func buildEnabledProviders(targetLanguage: String) -> [TranslationProvider] {
        configuration.defaultProviderKinds.compactMap { kind in
            makeProvider(for: kind, targetLanguage: targetLanguage)
        }
    }

    /// True only when every service is off. "AI on but no model" is
    /// surfaced inline as a segment error instead of via this empty state.
    var noTranslatorEnabled: Bool {
        configuration.availableProviderKinds.isEmpty
    }

    func makeProvider(for kind: TranslationProviderID, targetLanguage: String) -> TranslationProvider? {
        services.makeProvider(kind, targetLanguage, configuration)
    }

    /// Pre-flight placeholder segments used by `beginTextTranslation`. Mirrors
    /// what `translateSelection` will seed once it has the selection, so the
    /// hotkey-to-first-frame path doesn't flash an empty tooltip.
    func makePlaceholderSegments(targetLanguage: String) -> (api: [ProviderSegment], ai: ProviderSegment?) {
        var apiSegments: [ProviderSegment] = []
        var aiSegment: ProviderSegment? = nil
        for kind in configuration.defaultProviderKinds {
            let provider = makeProvider(for: kind, targetLanguage: targetLanguage)
            let segment = ProviderSegment(
                id: kind,
                displayName: provider?.displayName ?? kind.displayName,
                modelHint: provider?.modelHint,
                state: .loading
            )
            if kind == .ai {
                aiSegment = segment
            } else {
                apiSegments.append(segment)
            }
        }
        return (apiSegments, aiSegment)
    }

    /// Drive a single provider's translate() stream and patch the matching
    /// segment in `state` on each emission / final / failure. Streaming
    /// providers (AI) call this with many emissions; APIs call once.
    func run(provider: TranslationProvider, source: String, targetLanguage: String) async {
        let started = Date()
        do {
            for try await emission in provider.translate(text: source) {
                try Task.checkCancellation()
                let latencyMs = Int(Date().timeIntervalSince(started) * 1000)
                if emission.isFinal {
                    consecutiveFailures[provider.id] = 0
                    updateSegment(id: provider.id) { segment in
                        segment.state = .success(
                            output: emission.output,
                            latencyMs: latencyMs,
                            fromCache: false,
                            cacheInfo: nil
                        )
                        segment.consecutiveFailures = 0
                    }
                    // Cache only successful, non-untranslatable results that
                    // actually produced content.
                    if Self.shouldCache(source: source, output: emission.output) {
                        services.storeTranslation(emission.output, provider, source, targetLanguage, configuration)
                    } else {
                        AppLogger.log("cache skipped for \(provider.id.rawValue): untranslatable=\(emission.output.untranslatable)")
                    }
                } else {
                    updateSegment(id: provider.id) { segment in
                        segment.state = .streaming(raw: emission.raw, output: emission.output)
                    }
                }
            }
        } catch is CancellationError {
            // Surface nothing — a newer translation has already replaced our
            // segments; writing into a stale segment would race.
        } catch {
            consecutiveFailures[provider.id, default: 0] += 1
            let failures = consecutiveFailures[provider.id, default: 0]
            updateSegment(id: provider.id) { segment in
                segment.state = .failure(DisplayError(error))
                segment.consecutiveFailures = failures
            }
            AppLogger.log("provider \(provider.id.rawValue) failed (\(failures) in a row): \(error)")
            if provider.id.segmentKind == .api {
                fallbackAfterFailure(from: provider.id, source: source)
            }
        }
    }

    func lookupCache(for provider: TranslationProvider, source: String, targetLanguage: String) -> CachedTranslation? {
        services.cachedTranslation(provider, source, targetLanguage, configuration)
    }

    private func segment(for id: TranslationProviderID) -> ProviderSegment? {
        guard case .text(let segments) = state else { return nil }
        if let api = segments.api.first(where: { $0.id == id }) { return api }
        if segments.ai?.id == id { return segments.ai }
        return nil
    }

    /// Mutate the segment matching `id` in place. No-op if the current state
    /// isn't a text translation or no segment matches — covers the race
    /// where a newer selection arrived between this task's await and now.
    func updateSegment(id: TranslationProviderID, mutate: (inout ProviderSegment) -> Void) {
        if case .text(var segments) = state {
            if let index = segments.api.firstIndex(where: { $0.id == id }) {
                mutate(&segments.api[index])
                state = .text(segments)
                return
            }
            if var ai = segments.ai, ai.id == id {
                mutate(&ai)
                segments.ai = ai
                state = .text(segments)
            }
            return
        }

        // While the user re-edits the source of a manual translation, the
        // previous result lives in `inputPrevious`. Keep patching it so a
        // provider that is still streaming finishes instead of freezing
        // behind the editor.
        if case .input = state, var previous = inputPrevious {
            if let index = previous.api.firstIndex(where: { $0.id == id }) {
                mutate(&previous.api[index])
                inputPrevious = previous
                return
            }
            if var ai = previous.ai, ai.id == id {
                mutate(&ai)
                previous.ai = ai
                inputPrevious = previous
            }
        }
    }

    /// Decide whether a successful translation should land in the local
    /// cache. Skip when any of the following hold — caching long, unique,
    /// or low-value entries just bloats the LRU without ever paying off.
    ///
    /// Hit-rate gates (cheap):
    ///   1. Source spans multiple lines — paragraphs / articles / code
    ///      blocks. Re-selection probability ≈ 0.
    ///   2. Source longer than ~200 chars — even single-line, a sentence
    ///      that long is almost certainly something the user pasted
    ///      once and won't paste again.
    ///   3. Source contains an http/https URL — we don't translate URLs,
    ///      and any "translation" of a URL-containing chunk is best-effort.
    ///
    /// Quality gates:
    ///   4. Provider tagged the input as untranslatable (model self-report
    ///      for AI, source==result heuristic for API).
    ///   5. Output echoed the source unchanged (modulo case + whitespace)
    ///      with no extras — defensive fallback in case the flag was missed.
    ///   6. Result trimmed of whitespace + punctuation is empty — there
    ///      is nothing useful to remember.
    private static func shouldCache(source: String, output: TranslationOutput) -> Bool {
        let trimmedSource = source.trimmingCharacters(in: .whitespacesAndNewlines)

        // Hit-rate gates
        if trimmedSource.contains("\n") || trimmedSource.contains("\r") {
            return false
        }
        if trimmedSource.count > 200 {
            return false
        }
        if trimmedSource.range(of: #"https?://"#, options: .regularExpression) != nil {
            return false
        }

        // Quality gates
        if output.untranslatable { return false }
        guard let first = output.items.first else { return false }
        let strippedFirst = first.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if strippedFirst.isEmpty {
            return false
        }
        let normSource = trimmedSource.lowercased()
        let normResult = first.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normSource == normResult, !output.hasDescription, !output.hasPhonetic {
            return false
        }
        return true
    }
}
