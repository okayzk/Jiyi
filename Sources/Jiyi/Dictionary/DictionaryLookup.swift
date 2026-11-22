import Foundation

/// The dictionary feature's entry for other features (joined by
/// `AppDelegate`): one source's entry for a query, through the cache.
@MainActor
enum DictionaryLookup {
    /// Nil when the source has no entry, fails (Youdao offline) or the
    /// lookup was cancelled.
    static func entry(
        for query: String,
        in source: DictionarySource,
        bypassCache: Bool,
        cacheEnabled: Bool
    ) async -> DictionaryEntry? {
        let cacheKey = DictionaryCache.key(for: query, source: source)
        if !bypassCache, cacheEnabled,
           let cached = DictionaryCache.shared.get(key: cacheKey) {
            return cached
        }
        let entry: DictionaryEntry?
        switch source {
        case .youdao:
            do {
                entry = try await YoudaoDictionaryService().lookup(query)
            } catch {
                if !(error is CancellationError) {
                    AppLogger.log("youdao dict failed q=\(query): \(error)")
                }
                return nil
            }
        case .apple:
            // Offline, a few milliseconds.
            entry = AppleDictionaryService.shared.lookup(query)
        }
        guard let entry, !Task.isCancelled else { return nil }
        if cacheEnabled {
            DictionaryCache.shared.put(key: cacheKey, entry: entry)
        }
        return entry
    }
}
