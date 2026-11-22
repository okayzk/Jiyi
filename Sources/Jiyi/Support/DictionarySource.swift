import Foundation

/// Where a dictionary entry comes from. Settings orders the sources and sets
/// each one's mode; the card names its source and can switch to another.
enum DictionarySource: String, Codable, CaseIterable, Equatable {
    case youdao
    case apple

    var displayName: String {
        switch self {
        case .youdao: return L.pick("Youdao", "有道")
        case .apple: return L.pick("macOS Dictionary", "macOS 词典")
        }
    }
}
