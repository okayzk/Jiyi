import Foundation

/// What a result row can do besides showing text. Nil for read-only rows
/// (the previous result under the editor).
struct ResultRowControls {
    var switchTargets: [TranslationProviderID]
    var onSwitch: (TranslationProviderID) -> Void
    var onAddAll: () -> Void
    /// AI is listed by its model name in the switch menu.
    var displayName: (TranslationProviderID) -> String
    /// Turns the provider off; offered once it keeps failing.
    var onDisable: (() -> Void)?
}
