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

extension AppConfiguration {
    /// Sources looked up on every eligible selection, in order.
    var automaticDictionarySources: [DictionarySource] {
        dictionarySources.filter { $0.mode == .automatic }.map(\.source)
    }

    /// Sources a card can switch to: every one that isn't off, in order.
    var availableDictionarySources: [DictionarySource] {
        dictionarySources.filter { $0.mode != .off }.map(\.source)
    }

    func dictionaryMode(_ source: DictionarySource) -> ServiceMode {
        dictionarySources.first { $0.source == source }?.mode ?? .off
    }

    /// Whether `source` is the only automatic one, which must stay automatic.
    func isLastAutomaticDictionarySource(_ source: DictionarySource) -> Bool {
        automaticDictionarySources == [source]
    }

    mutating func setDictionaryMode(_ mode: ServiceMode, for source: DictionarySource) {
        guard let index = dictionarySources.firstIndex(where: { $0.source == source }) else { return }
        dictionarySources[index].mode = mode
    }

    /// Moves sources as a list's `onMove` reports it.
    mutating func moveDictionarySources(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { dictionarySources[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for index in source.sorted(by: >) {
            dictionarySources.remove(at: index)
        }
        dictionarySources.insert(contentsOf: moving, at: insertAt)
    }
}
