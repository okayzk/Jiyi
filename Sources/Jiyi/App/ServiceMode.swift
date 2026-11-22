import Foundation

/// How a translation service takes part, as the settings list offers it:
/// used on every translation, only when picked from a result's switch menu,
/// or not at all. Stored as the service's on/off state plus its membership
/// in `defaultProviderIDs`. Dictionary sources use the same three modes
/// (see `DictionarySourceSetting`).
enum ServiceMode: String, Codable, CaseIterable, Identifiable {
    case automatic
    case onDemand
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return L.pick("Automatic", "自动翻译")
        case .onDemand: return L.pick("On Demand", "按需")
        case .off: return L.pick("Off", "关闭")
        }
    }
}

extension AppConfiguration {
    func serviceMode(_ kind: TranslationProviderID) -> ServiceMode {
        guard isServiceEnabled(kind) else { return .off }
        return defaultProviderIDs.contains(kind.rawValue) ? .automatic : .onDemand
    }

    /// Whether `kind` is the only service still translating automatically,
    /// which must not be turned away from automatic.
    func isLastAutomaticService(_ kind: TranslationProviderID) -> Bool {
        serviceMode(kind) == .automatic
            && availableProviderKinds.filter { serviceMode($0) == .automatic }.count == 1
    }

    mutating func setServiceMode(_ mode: ServiceMode, for kind: TranslationProviderID) {
        let enabled = mode != .off
        if kind == .ai {
            aiEnabled = enabled
        } else if let index = apiProviders.firstIndex(where: { $0.kind == kind }) {
            apiProviders[index].enabled = enabled
        }
        defaultProviderIDs.removeAll { $0 == kind.rawValue }
        if mode == .automatic {
            defaultProviderIDs.append(kind.rawValue)
        }
    }

    /// Moves services as a list's `onMove` reports it.
    mutating func moveServices(fromOffsets source: IndexSet, toOffset destination: Int) {
        var order = orderedServices.map(\.rawValue)
        let moving = source.map { order[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for index in source.sorted(by: >) {
            order.remove(at: index)
        }
        order.insert(contentsOf: moving, at: insertAt)
        serviceOrder = order
    }
}
