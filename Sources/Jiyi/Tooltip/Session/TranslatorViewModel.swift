// Modified by Targo contributors.
import AppKit
import Combine
import Foundation

@MainActor
final class TranslatorViewModel: ObservableObject {
    @Published var state: TranslationState = .idle
    @Published private(set) var configuration: AppConfiguration
    /// Draft text for the manual-entry editor. Lives here (not in the
    /// SwiftUI view) so the input box can be prefilled when the user
    /// re-edits the source of a finished manual translation.
    @Published var inputDraft: String = ""
    /// The manual translation the user is currently re-editing, shown
    /// below the editor while they type. Provider tasks keep updating this
    /// snapshot, so a translation that is still streaming doesn't freeze
    /// when the editor opens.
    @Published var inputPrevious: TextSegments?
    /// Bumped whenever a new translation starts. The tooltip resets its
    /// per-result collapse state on a change; a provider switch does not
    /// bump it because that's still the same translation.
    @Published var translationGeneration: Int = 0

    let settingsStore: SettingsStore
    let services: SessionServices
    private var cancellables = Set<AnyCancellable>()
    /// Tasks driving the currently-visible text translation — one per
    /// active provider segment, keyed by provider so a single result can
    /// be switched without disturbing the others. Replaced wholesale
    /// whenever a new selection arrives so older results can't write into
    /// the newer state.
    var activeTextSegmentTasks: [TranslationProviderID: Task<Void, Never>] = [:]
    /// One dictionary lookup at a time. Dictionary data is auxiliary: it must
    /// never keep a translation task alive or block the normal provider rows.
    var activeDictionaryTask: Task<Void, Never>?
    /// Per-provider run of failures since the last success, in memory only.
    /// Drives the collapsed "failed N times · Disable" row so a blocked
    /// endpoint stops shouting a full error on every translation.
    var consecutiveFailures: [TranslationProviderID: Int] = [:]

    init(settingsStore: SettingsStore, services: SessionServices) {
        self.settingsStore = settingsStore
        self.services = services
        self.configuration = settingsStore.configuration

        settingsStore.$configuration
            .sink { [weak self] configuration in
                self?.configuration = configuration
            }
            .store(in: &cancellables)
    }

    func readCurrentSelection() async throws -> SelectedText {
        try await services.readSelection()
    }

    /// Seed the visible state with placeholder segments so the tooltip can
    /// render its spinners immediately, before any provider has replied.
    /// Caller invokes this synchronously from the hotkey handler so we beat
    /// the network on screen.
    func beginTextTranslation(source: String, preservesLineBreaks: Bool = false) {
        translationGeneration += 1
        inputDraft = ""
        inputPrevious = nil
        let languages = resolveLanguages(for: source)
        let segments = makePlaceholderSegments(targetLanguage: languages.target)
        if segments.api.isEmpty && segments.ai == nil {
            state = .text(TextSegments(
                source: source,
                api: [],
                ai: nil,
                bothDisabled: true,
                preservesLineBreaks: preservesLineBreaks
            ))
        } else {
            state = .text(TextSegments(
                source: source,
                api: segments.api,
                ai: segments.ai,
                bothDisabled: false,
                sourceLanguage: languages.source,
                targetLanguage: languages.target,
                preservesLineBreaks: preservesLineBreaks
            ))
        }
    }

    /// Detected source language (header label) plus the target language the
    /// providers should translate into. When the source is confidently
    /// already in the target language, swap to the secondary target —
    /// otherwise every provider would just echo the input as untranslatable.
    func resolveLanguages(for source: String) -> (source: String?, target: String) {
        let detection = LanguageDetector.detect(source)
        var target = configuration.targetLanguage
        let secondary = configuration.secondaryTargetLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetCode = LanguageCode.bcp47(from: target)?.lowercased()
        let secondaryCode = LanguageCode.bcp47(from: secondary)?.lowercased()

        var sourceCode = detection?.code
        var confidence = detection?.confidence ?? 0

        // Short Latin words are inherently ambiguous ("General" is both
        // English and Spanish; NaturalLanguage picks Spanish at 0.78). If the
        // recognizer picked a language outside the user's configured pair,
        // prefer a Latin language from that pair. Sentences are left alone.
        if LanguageDetector.isShortLatinPhrase(source) {
            let configured = [targetCode, secondaryCode].compactMap { $0 }
            let detectedPrimary = sourceCode.map(LanguageDetector.primary)
            let isConfigured = detectedPrimary.map { primary in
                configured.contains { LanguageDetector.primary($0) == primary }
            } ?? false
            if !isConfigured, let latin = configured.first(where: LanguageDetector.isLatin) {
                sourceCode = latin
                confidence = max(confidence, 0.5)
            }
        }

        if let sourceCode, confidence >= 0.5,
           !secondary.isEmpty, secondary != target,
           let targetCode,
           LanguageDetector.primary(sourceCode) == LanguageDetector.primary(targetCode) {
            target = secondary
        }
        return (sourceCode, target)
    }

    /// Kick off the configured text providers in parallel. Cache lookups
    /// happen per-segment up front; on cache miss we spawn a Task per
    /// provider and let each one update its own segment as it completes.
    func translateSelection(
        _ selection: SelectedText,
        bypassCache: Bool = false,
        preservesLineBreaks: Bool = false
    ) async {
        cancelActiveTextTasks()

        // Selected text copied from PDFs / web pages often carries the
        // source app's visual line wraps (one newline per rendered line).
        // Fold them back into sentences before language detection, cache
        // lookup and provider fan-out, so a wrapped sentence is translated
        // as one unit instead of several fragments. Manual input keeps the
        // user's own line breaks.
        let source = preservesLineBreaks
            ? selection.text
            : TextReflow.joiningSoftWraps(selection.text)
        if source != selection.text {
            AppLogger.log("reflow joined soft wraps: \(selection.text.count) -> \(source.count) chars")
        }

        let languages = resolveLanguages(for: source)
        let providers = buildEnabledProviders(targetLanguage: languages.target)

        // Dictionary-first mode: for eligible words/phrases, wait for the
        // dictionary before calling any translation provider. A hit shows the
        // card alone; a miss starts the normal providers.
        let dictionaryFirst = configuration.dictionaryEnabled
            && configuration.dictionarySkipsTranslation
            && DictionaryEligibility.isEligible(
                text: source,
                targetLanguage: configuration.targetLanguage,
                secondaryTargetLanguage: configuration.secondaryTargetLanguage,
                maxWords: configuration.dictionaryMaxWords
            )
        if dictionaryFirst {
            state = .text(TextSegments(
                source: source,
                api: [],
                ai: nil,
                bothDisabled: false,
                sourceLanguage: "en",
                targetLanguage: preferredChineseTarget(),
                preservesLineBreaks: preservesLineBreaks,
                dictionary: DictionarySegment(state: .loading),
                dictionaryFirst: true
            ))
            startDictionaryLookupIfNeeded(
                source: source,
                bypassCache: bypassCache,
                markLoading: false,
                onMiss: { [weak self] in
                    self?.startProvidersAfterDictionaryMiss(bypassCache: bypassCache)
                }
            )
            return
        }

        if noTranslatorEnabled {
            // Both top-level switches are off — short-circuit to the
            // empty-state tooltip with the "Open settings" CTA.
            state = .text(TextSegments(
                source: source,
                api: [],
                ai: nil,
                bothDisabled: true,
                preservesLineBreaks: preservesLineBreaks
            ))
            return
        }
        if providers.isEmpty {
            // Switches are on but every resolved provider was filtered out
            // (e.g. API toggle on with every provider disabled). Render an
            // explanatory empty state so the user doesn't get a silent
            // tooltip with no segments.
            state = .text(TextSegments(
                source: source,
                api: [],
                ai: nil,
                bothDisabled: true,
                preservesLineBreaks: preservesLineBreaks
            ))
            return
        }

        startProviderTranslation(
            source: source,
            preservesLineBreaks: preservesLineBreaks,
            languages: languages,
            providers: providers,
            bypassCache: bypassCache
        )
        startDictionaryLookupIfNeeded(source: source, bypassCache: bypassCache)
    }

    func showError(_ error: Error) {
        state = .failure(DisplayError(error))
    }
}
