// Modified by Targo contributors.
import Foundation

/// The translation feature's entry for other features (joined by
/// `AppDelegate`): makes a service for a language, and reads and writes its
/// cached results.
@MainActor
enum TranslationService {
    static func makeProvider(
        _ kind: TranslationProviderID,
        targetLanguage: String,
        configuration: AppConfiguration
    ) -> TranslationProvider? {
        switch kind {
        case .ai:
            // The AI service reads its target from the configuration.
            var config = configuration
            config.targetLanguage = targetLanguage
            return OpenAIProvider(configuration: config)
        case .google:
            return GoogleProvider(targetLanguage: targetLanguage)
        case .microsoft:
            return MicrosoftProvider(targetLanguage: targetLanguage)
        case .deepl:
            return DeepLProvider(targetLanguage: targetLanguage)
        case .system:
            guard #available(macOS 26.0, *) else { return nil }
            return SystemTranslationProvider(targetLanguage: targetLanguage)
        }
    }

    static func cached(
        _ provider: TranslationProvider,
        source: String,
        targetLanguage: String,
        configuration: AppConfiguration
    ) -> CachedTranslation? {
        let key = cacheKey(provider, source: source, targetLanguage: targetLanguage, configuration: configuration)
        guard let entry = TranslationCache.shared.get(key: key) else { return nil }
        return CachedTranslation(output: entry.output, createdAt: entry.createdAt, source: entry.source)
    }

    static func store(
        _ output: TranslationOutput,
        from provider: TranslationProvider,
        source: String,
        targetLanguage: String,
        configuration: AppConfiguration
    ) {
        TranslationCache.shared.put(
            key: cacheKey(provider, source: source, targetLanguage: targetLanguage, configuration: configuration),
            source: provider.id.segmentKind,
            output: output,
            model: provider.modelHint ?? provider.displayName,
            sourceText: source
        )
    }

    /// AI keys carry the model and the phonetic / explanation switches, so
    /// changing them misses; see `TranslationCache`.
    private static func cacheKey(
        _ provider: TranslationProvider,
        source: String,
        targetLanguage: String,
        configuration: AppConfiguration
    ) -> String {
        switch provider.id.segmentKind {
        case .ai:
            var config = configuration
            config.targetLanguage = targetLanguage
            return TranslationCache.makeAIKey(text: source, configuration: config)
        case .api:
            return TranslationCache.makeProviderKey(providerID: provider.id, text: source, targetLanguage: targetLanguage)
        }
    }
}
