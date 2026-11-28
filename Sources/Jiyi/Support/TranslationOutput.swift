// Modified by Targo contributors.
import Foundation

struct TranslationOutput: Equatable, Codable {
    /// The concatenated translation; for multi-meaning results this is `items` joined by newline,
    /// so a single "Copy" still produces sensible text. UI should render `items` when length > 1.
    var result: String
    /// One or more meanings. Always non-empty for a successful parse.
    var items: [String]
    var phonetic: String?
    var description: String?
    /// True when the model signaled `<jiyi-translatable>false</jiyi-translatable>`
    /// — input has no meaningful translation (proper noun / brand / code
    /// identifier / already-target-language). Callers skip caching those
    /// entries. Default `false` of this Swift field means "translatable"
    /// (no flag = normal translation).
    var untranslatable: Bool = false

    static let empty = TranslationOutput(result: "", items: [], phonetic: nil, description: nil, untranslatable: false)

    var hasPhonetic: Bool { !(phonetic ?? "").isEmpty }
    var hasDescription: Bool { !(description ?? "").isEmpty }
}
