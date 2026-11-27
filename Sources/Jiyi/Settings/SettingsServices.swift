import Combine

/// 设置窗口从其他功能读取的当前值，以及用户能在面板里触发的操作。
@MainActor
final class SettingsServices: ObservableObject {
    let objectWillChange: AnyPublisher<Void, Never>
    let cacheCounts: () -> (aiCount: Int, apiCount: Int, totalBytes: Int)
    let dailyCounts: () -> [DailyTranslationCount]
    let clearCacheAndStats: () -> Void
    let providerHealth: (TranslationProviderID) -> ProviderHealth
    let checkAPIProviders: () -> Void
    let checkAI: (AppConfiguration) async -> ProviderHealth
    let installedDictionaryName: () -> String?
    let probeYoudao: () async throws -> Bool
    let pauseHotKeys: (Bool) -> Void

    init(
        objectWillChange: AnyPublisher<Void, Never>,
        cacheCounts: @escaping () -> (aiCount: Int, apiCount: Int, totalBytes: Int),
        dailyCounts: @escaping () -> [DailyTranslationCount],
        clearCacheAndStats: @escaping () -> Void,
        providerHealth: @escaping (TranslationProviderID) -> ProviderHealth,
        checkAPIProviders: @escaping () -> Void,
        checkAI: @escaping (AppConfiguration) async -> ProviderHealth,
        installedDictionaryName: @escaping () -> String?,
        probeYoudao: @escaping () async throws -> Bool,
        pauseHotKeys: @escaping (Bool) -> Void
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
