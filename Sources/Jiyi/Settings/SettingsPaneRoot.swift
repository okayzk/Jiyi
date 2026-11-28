// Modified by Targo contributors.
import SwiftUI

/// Routes one tab to its pane. Observing the model here re-renders the pane
/// whenever the draft changes, which also picks up a new interface language.
struct SettingsPaneRoot: View {
    @ObservedObject var model: SettingsModel
    let pane: SettingsWindowController.Pane
    let onQuit: () -> Void

    var body: some View {
        switch pane {
        case .general:
            SettingsGeneralPage(draft: $model.draft, save: model.save, onQuit: onQuit)
        case .appearance:
            SettingsAppearancePage(draft: $model.draft, save: model.save)
        case .translation:
            SettingsTranslationPage(draft: $model.draft, save: model.save, debouncedSave: model.debouncedSave)
        case .dictionary:
            SettingsDictionaryPage(draft: $model.draft, save: model.save)
        case .shortcuts:
            SettingsShortcutsPage(draft: $model.draft, save: model.save)
        case .advanced:
            SettingsAdvancedPage(
                draft: $model.draft,
                save: model.save,
                debouncedSave: model.debouncedSave,
                resetToDefaults: model.resetToDefaults
            )
        case .about:
            SettingsAboutPage()
        }
    }
}
