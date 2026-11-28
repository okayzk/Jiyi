// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    /// Dictionary-first lookup missed: start the normal providers on the
    /// selection that is already on screen. If there are no usable
    /// translators, fall back to the usual empty state.
    func startProvidersAfterDictionaryMiss(bypassCache: Bool) {
        guard case .text(let segments) = state, segments.dictionaryFirst else { return }

        let languages = resolveLanguages(for: segments.source)
        let providers = buildEnabledProviders(targetLanguage: languages.target)
        if noTranslatorEnabled || providers.isEmpty {
            state = .text(TextSegments(
                source: segments.source,
                api: [],
                ai: nil,
                bothDisabled: true,
                preservesLineBreaks: segments.preservesLineBreaks
            ))
            return
        }

        startProviderTranslation(
            source: segments.source,
            preservesLineBreaks: segments.preservesLineBreaks,
            languages: languages,
            providers: providers,
            bypassCache: bypassCache
        )
    }

    /// The Chinese target shown while a dictionary-first lookup is running.
    func preferredChineseTarget() -> String {
        if DictionaryEligibility.isSimplifiedChinese(configuration.targetLanguage) {
            return configuration.targetLanguage
        }
        if DictionaryEligibility.isSimplifiedChinese(configuration.secondaryTargetLanguage) {
            return configuration.secondaryTargetLanguage
        }
        return configuration.targetLanguage
    }

    // MARK: - Dictionary lookup

    /// Dictionary data is auxiliary: start it in parallel with the normal
    /// providers, never let it block them, and hide it silently when every
    /// automatic source misses (see `DictionarySourceSetting`).
    func startDictionaryLookupIfNeeded(
        source: String,
        bypassCache: Bool,
        markLoading: Bool = true,
        onMiss: (() -> Void)? = nil
    ) {
        guard configuration.dictionaryEnabled,
              DictionaryEligibility.isEligible(
                  text: source,
                  targetLanguage: configuration.targetLanguage,
                  secondaryTargetLanguage: configuration.secondaryTargetLanguage,
                  maxWords: configuration.dictionaryMaxWords
              ) else {
            return
        }

        let generation = translationGeneration
        activeDictionaryTask?.cancel()
        if markLoading {
            updateDictionary(DictionarySegment(state: .loading), generation: generation)
        }
        activeDictionaryTask = Task { [weak self] in
            guard let self else { return }
            await self.runDictionaryLookup(
                query: source.trimmingCharacters(in: .whitespacesAndNewlines),
                bypassCache: bypassCache,
                generation: generation,
                onMiss: onMiss
            )
        }
    }

    /// Tries the automatic sources in order; the first entry found is the
    /// card. A source that fails (Youdao offline) counts as a miss.
    private func runDictionaryLookup(
        query: String,
        bypassCache: Bool,
        generation: Int,
        onMiss: (() -> Void)?
    ) async {
        for source in configuration.automaticDictionarySources {
            guard let entry = await lookUp(query, in: source, bypassCache: bypassCache) else {
                if Task.isCancelled { return }
                continue
            }
            updateDictionary(
                DictionarySegment(state: .success(entry)),
                generation: generation,
                clearDictionaryFirst: true
            )
            return
        }
        guard !Task.isCancelled else { return }

        // Dictionary-first mode: keep the loading state until the provider
        // seeding replaces it, so the onMiss handler can see the flag.
        if let onMiss {
            guard generation == translationGeneration else { return }
            onMiss()
        } else {
            updateDictionary(nil, generation: generation)
        }
    }

    /// One source's entry for `query`, from the cache when allowed; nil when
    /// it has none, fails or the lookup was cancelled.
    private func lookUp(_ query: String, in source: DictionarySource, bypassCache: Bool) async -> DictionaryEntry? {
        await services.lookUpWord(query, source, bypassCache, configuration.cacheEnabled)
    }

    /// The card's switch: look `source` up for the selection on screen. A
    /// miss shows as a line in the card, with the switch still there.
    func switchDictionarySource(to source: DictionarySource) {
        guard case .text(let segments) = state else { return }
        let query = segments.source.trimmingCharacters(in: .whitespacesAndNewlines)
        let generation = translationGeneration
        activeDictionaryTask?.cancel()
        updateDictionary(DictionarySegment(state: .loading, requestedSource: source), generation: generation)
        activeDictionaryTask = Task { [weak self] in
            guard let self else { return }
            let entry = await self.lookUp(query, in: source, bypassCache: false)
            guard !Task.isCancelled else { return }
            self.updateDictionary(
                DictionarySegment(state: entry.map { .success($0) } ?? .notFound(source), requestedSource: source),
                generation: generation,
                clearDictionaryFirst: entry != nil
            )
        }
    }

    private func updateDictionary(
        _ dictionary: DictionarySegment?,
        generation: Int,
        clearDictionaryFirst: Bool = false
    ) {
        guard generation == translationGeneration,
              case .text(var segments) = state else {
            return
        }
        segments.dictionary = dictionary
        if clearDictionaryFirst {
            segments.dictionaryFirst = false
        }
        state = .text(segments)
    }
}
