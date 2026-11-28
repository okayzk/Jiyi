// Modified by Targo contributors.
import SwiftUI

/// Translation: target languages, every service in one ordered list, the AI
/// configuration (folded), and the fallback.
struct SettingsTranslationPage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void
    var debouncedSave: () -> Void

    var body: some View {
        SettingsPage {
            SettingsSection(
                footer: L.pick(
                    "Text already in the target language is translated into the secondary language.",
                    "原文已经是目标语言时，改译成第二目标语言。"
                )
            ) {
                languagePickerRow(
                    title: L.pick("Target Language", "目标语言"),
                    id: "settings.translation.targetLanguage",
                    selection: $draft.targetLanguage
                )
                SettingsRowDivider()
                languagePickerRow(
                    title: L.pick("Secondary Language", "第二目标语言"),
                    id: "settings.translation.secondaryLanguage",
                    selection: $draft.secondaryTargetLanguage
                )
            }
            SettingsSection(
                title: L.pick("Services", "服务"),
                footer: L.pick(
                    "Drag to reorder; the first gives the main result. On Demand services are in each result's switch menu.",
                    "拖动调整顺序，排第一的给出主结果。「按需」的服务在结果的切换菜单里。"
                )
            ) {
                SettingsServiceList(draft: $draft, save: save)
            }
            SettingsAISection(draft: $draft, save: save, debouncedSave: debouncedSave)
            SettingsSection {
                SettingsToggleRow(
                    title: L.pick("Fall Back to Other Services", "失败时改用其他服务"),
                    subtitle: L.pick(
                        "When a service fails, add the other API services that are on.",
                        "某个服务失败时，自动加上其他已开启的 API 服务。"
                    ),
                    id: "settings.translation.apiFallback",
                    isOn: $draft.apiFallbackEnabled,
                    onChange: save
                )
            }
        }
    }

    /// A saved free-form value not in the preset list is kept above a
    /// divider so older configurations still show their selection.
    private func languagePickerRow(title: String, id: String, selection: Binding<String>) -> some View {
        let isCustom = !selection.wrappedValue.isEmpty
            && !TargetLanguagePreset.all.contains(selection.wrappedValue)
        return SettingsRow(title: title, id: id) {
            Picker(title, selection: selection) {
                if isCustom {
                    Text(selection.wrappedValue).tag(selection.wrappedValue)
                    Divider()
                }
                ForEach(TargetLanguagePreset.all, id: \.self) { preset in
                    Text(preset).tag(preset)
                }
            }
            .labelsHidden()
            .frame(width: SettingsStyle.pickerWidth)
            .onChange(of: selection.wrappedValue) { save() }
        }
    }
}
