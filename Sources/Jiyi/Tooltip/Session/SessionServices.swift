import Foundation

/// What a translation session takes from other features. `AppDelegate`
/// fills it in, so the tooltip uses no other feature's types.
@MainActor
struct SessionServices {
    var readSelection: () async throws -> SelectedText
    var makeProvider: (TranslationProviderID, _ targetLanguage: String, AppConfiguration) -> TranslationProvider?
    var cachedTranslation: (TranslationProvider, _ source: String, _ targetLanguage: String, AppConfiguration) -> CachedTranslation?
    var storeTranslation: (TranslationOutput, TranslationProvider, _ source: String, _ targetLanguage: String, AppConfiguration) -> Void
    /// Counts a translation the user asked for, cached or not.
    var recordTranslation: () -> Void
    /// Counts a translation that called a service.
    var recordCacheMiss: () -> Void
    var lookUpWord: (_ query: String, DictionarySource, _ bypassCache: Bool, _ cacheEnabled: Bool) async -> DictionaryEntry?
    /// Streams the AI vision translation of a screenshot; returns the full
    /// raw response.
    var translateScreenshot: (_ imageData: Data, AppConfiguration, _ onDelta: @escaping (String) -> Void) async throws -> String
}
