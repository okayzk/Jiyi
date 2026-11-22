import Foundation

/// Joins the features: what the tooltip's sessions take from translation,
/// dictionary and selection, as callbacks.
extension AppDelegate {
    static func sessionServices(selection: SelectedTextProvider) -> SessionServices {
        SessionServices(
            readSelection: { try await selection.selectedText() },
            makeProvider: { kind, target, configuration in
                TranslationService.makeProvider(kind, targetLanguage: target, configuration: configuration)
            },
            cachedTranslation: { provider, source, target, configuration in
                TranslationService.cached(provider, source: source, targetLanguage: target, configuration: configuration)
            },
            storeTranslation: { output, provider, source, target, configuration in
                TranslationService.store(output, from: provider, source: source, targetLanguage: target, configuration: configuration)
            },
            recordTranslation: { TranslationStats.shared.recordTranslation() },
            recordCacheMiss: { TranslationStats.shared.recordCacheMiss() },
            lookUpWord: { query, source, bypassCache, cacheEnabled in
                await DictionaryLookup.entry(for: query, in: source, bypassCache: bypassCache, cacheEnabled: cacheEnabled)
            },
            translateScreenshot: { imageData, configuration, onDelta in
                try await ScreenshotVisionService(configuration: configuration)
                    .streamTranslateScreenshot(imageData, onDelta: onDelta)
            }
        )
    }
}
