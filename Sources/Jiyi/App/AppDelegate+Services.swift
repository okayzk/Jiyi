// Modified by Targo contributors.
import Combine
import Foundation

/// Joins the features: what the tooltip's sessions take from translation,
/// dictionary and selection, as callbacks.
extension AppDelegate {
    static func settingsServices() -> SettingsServices {
        let cache = TranslationCache.shared
        let stats = TranslationStats.shared
        let health = ProviderHealthMonitor.shared
        return SettingsServices(
            objectWillChange: Publishers.Merge3(cache.objectWillChange, stats.objectWillChange, health.objectWillChange)
                .eraseToAnyPublisher(),
            cacheCounts: { (cache.aiCount, cache.apiCount, cache.totalBytes) },
            dailyCounts: { stats.dailyCounts(days: 14) },
            clearCacheAndStats: {
                cache.clear()
                stats.clear()
                DictionaryCache.shared.clear()
            },
            providerHealth: health.status(for:),
            checkAPIProviders: { health.checkAPIProviders() },
            checkAI: health.checkAI(configuration:),
            installedDictionaryName: { AppleDictionaryService.shared.installedDictionaryName() },
            probeYoudao: { try await YoudaoDictionaryService().lookup("hello") != nil },
            pauseHotKeys: { GlobalHotKeyMonitor.bindingsPaused = $0 }
        )
    }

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
