// Modified by Targo contributors.
import Foundation

/// Persisted enablement / ordering for a single API provider (Google,
/// Microsoft, …). `id` matches the `TranslationProviderID` rawValue so we
/// can resolve it back to a concrete `TranslationProvider` at runtime.
struct APIProviderEntry: Codable, Equatable, Identifiable {
    var id: String
    var enabled: Bool

    init(id: String, enabled: Bool) {
        self.id = id
        self.enabled = enabled
    }

    init(kind: TranslationProviderID, enabled: Bool) {
        self.id = kind.rawValue
        self.enabled = enabled
    }

    var kind: TranslationProviderID? { TranslationProviderID(rawValue: id) }
}
