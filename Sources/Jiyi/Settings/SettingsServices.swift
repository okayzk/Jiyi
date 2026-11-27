import Combine

/// 设置窗口从其他功能读取的当前值，以及用户能在面板里触发的操作。
final class SettingsServices: ObservableObject {
    let objectWillChange: AnyPublisher<Void, Never>
    let cacheCounts: @MainActor () -> (aiCount: Int, apiCount: Int, totalBytes: Int)
    let dailyCounts: @MainActor () -> [DailyTranslationCount]
    let clearCacheAndStats: @MainActor () -> Void
    let providerHealth: @MainActor (TranslationProviderID) -> ProviderHealth
    let checkAPIProviders: @MainActor () -> Void
    let checkAI: @MainActor (AppConfiguration) async -> ProviderHealth
    let installedDictionaryName: @MainActor () -> String?
    let probeYoudao: @MainActor () async throws -> Bool
    let pauseHotKeys: @MainActor (Bool) -> Void

    init(
        objectWillChange: AnyPublisher<Void, Never>,
        cacheCounts: @escaping @MainActor () -> (aiCount: Int, apiCount: Int, totalBytes: Int),
        dailyCounts: @escaping @MainActor () -> [DailyTranslationCount],
        clearCacheAndStats: @escaping @MainActor () -> Void,
        providerHealth: @escaping @MainActor (TranslationProviderID) -> ProviderHealth,
        checkAPIProviders: @escaping @MainActor () -> Void,
        checkAI: @escaping @MainActor (AppConfiguration) async -> ProviderHealth,
        installedDictionaryName: @escaping @MainActor () -> String?,
        probeYoudao: @escaping @MainActor () async throws -> Bool,
        pauseHotKeys: @escaping @MainActor (Bool) -> Void
    ) {
        self.objectWillChange = objectWillChange
        self.cacheCounts = cacheCounts
        self.dailyCounts = dailyCounts
        self.clearCacheAndStats = clearCacheAndStats
        self.providerHealth = providerHealth
        self.checkAPIProviders = checkAPIProviders
        self.checkAI = checkAI
        self.installedDictionaryName = installedDictionaryName
        self.probeYoudao = probeYoudao
        self.pauseHotKeys = pauseHotKeys
    }
}
