// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    /// Create an independent session for a pinned note. The note receives
    /// the current state and its own provider tasks, so switching,
    /// collapsing, and re-editing behave exactly like the live tooltip.
    /// Returns nil when there is nothing meaningful to pin.
    func makeDetachedSession() -> TranslatorViewModel? {
        switch state {
        case .text(let segments):
            guard segments.hasAnyContent else { return nil }
        case .screenshotSuccess(let output, _, _),
             .screenshotStreaming(_, let output, _, _):
            guard !output.items.isEmpty else { return nil }
        case .input:
            break
        case .idle, .screenshotLoading, .failure:
            return nil
        }

        let session = TranslatorViewModel(settingsStore: settingsStore, services: services)
        session.state = state
        session.translationGeneration = translationGeneration
        session.inputDraft = inputDraft
        session.inputPrevious = inputPrevious
        cancelActiveTextTasks()
        if case .text = state {
            session.resumeUnfinishedSegments()
        }
        return session
    }

    /// Take over a pinned note's session when it is unpinned back into the
    /// live tooltip. Unfinished providers are restarted on this session.
    func adoptState(from other: TranslatorViewModel) {
        cancelActiveTextTasks()
        other.cancelActiveTranslations()
        state = other.state
        inputDraft = other.inputDraft
        inputPrevious = other.inputPrevious
        translationGeneration = other.translationGeneration
        if case .text = state {
            resumeUnfinishedSegments()
        }
    }

    /// Public hook for a note that is closing: stop its network work.
    func cancelActiveTranslations() {
        cancelActiveTextTasks()
    }

    func cancelActiveTextTasks() {
        for task in activeTextSegmentTasks.values { task.cancel() }
        activeTextSegmentTasks.removeAll()
        activeDictionaryTask?.cancel()
        activeDictionaryTask = nil
    }

    /// Restart providers whose segment was still loading or streaming when
    /// a session was detached/adopted. Completed and failed segments are
    /// kept, and a cache hit is applied without another request.
    private func resumeUnfinishedSegments() {
        guard case .text(let segments) = state,
              !segments.targetLanguage.isEmpty else {
            return
        }
        let source = segments.source
        let target = segments.targetLanguage

        for segment in segments.allSegments {
            switch segment.state {
            case .success, .failure:
                continue
            case .loading, .streaming:
                guard let provider = makeProvider(for: segment.id, targetLanguage: target) else { continue }
                if let entry = lookupCache(for: provider, source: source, targetLanguage: target) {
                    updateSegment(id: segment.id) { current in
                        current.state = .success(
                            output: entry.output,
                            latencyMs: nil,
                            fromCache: true,
                            cacheInfo: CacheInfo(cachedAt: entry.createdAt, source: entry.source)
                        )
                    }
                    continue
                }
                let task: Task<Void, Never> = Task { [weak self] in
                    guard let self else { return }
                    await self.run(provider: provider, source: source, targetLanguage: target)
                }
                activeTextSegmentTasks[segment.id] = task
            }
        }

        if let dictionary = segments.dictionary, case .loading = dictionary.state,
           let requested = dictionary.requestedSource {
            switchDictionarySource(to: requested)
        } else if let dictionary = segments.dictionary, case .loading = dictionary.state {
            let onMiss: (() -> Void)? = segments.dictionaryFirst
                ? { [weak self] in self?.startProvidersAfterDictionaryMiss(bypassCache: false) }
                : nil
            startDictionaryLookupIfNeeded(
                source: source,
                bypassCache: false,
                markLoading: false,
                onMiss: onMiss
            )
        }
    }
}
