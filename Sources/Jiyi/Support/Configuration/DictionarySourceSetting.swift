import Foundation

/// One dictionary source's place in Settings. Automatic sources are tried in
/// order and the first entry found is the card, since a card shows one
/// entry; on-demand sources wait in the card's switch menu.
struct DictionarySourceSetting: Codable, Equatable {
    var source: DictionarySource
    var mode: ServiceMode

    /// Youdao first (words and phrases), the macOS dictionary as the offline
    /// fallback for single words.
    static let defaults: [DictionarySourceSetting] = DictionarySource.allCases.map {
        DictionarySourceSetting(source: $0, mode: .automatic)
    }

    /// Every known source exactly once, and at least one automatic, whatever
    /// was saved.
    static func healed(_ settings: [DictionarySourceSetting]) -> [DictionarySourceSetting] {
        var seen = Set<DictionarySource>()
        var healed = settings.filter { seen.insert($0.source).inserted }
        for setting in defaults where !seen.contains(setting.source) {
            healed.append(setting)
        }
        if !healed.contains(where: { $0.mode == .automatic }) {
            healed[0].mode = .automatic
        }
        return healed
    }
}
