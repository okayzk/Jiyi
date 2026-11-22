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
