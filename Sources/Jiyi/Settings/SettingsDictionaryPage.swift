import AppKit
import SwiftUI

/// Dictionary: the switch, the sources in lookup order, and which
/// selections are looked up.
struct SettingsDictionaryPage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void

    var body: some View {
        SettingsPage {
            SettingsSection(
                footer: L.pick(
                    "English words and phrases up to the word limit get a dictionary entry when translating into Simplified Chinese.",
                    "译成简体中文时，不超过词数上限的英文单词和短语会显示词典释义。"
                )
            ) {
                SettingsToggleRow(
                    title: L.pick("Look Up Words", "查词"),
                    id: "settings.dictionary.enabled",
                    isOn: $draft.dictionaryEnabled,
                    onChange: save
                )
            }
            Group {
                SettingsSection(title: L.pick("Sources", "来源")) {
                    SettingsDictionarySourceList(draft: $draft, save: save)
                }
                lookupSection
            }
            .disabled(!draft.dictionaryEnabled)
            .opacity(draft.dictionaryEnabled ? 1 : SettingsStyle.disabledOpacity)
        }
    }

    private var lookupSection: some View {
        SettingsSection {
            SettingsToggleRow(
                title: L.pick("Skip Translation When Found", "查到释义时不再翻译"),
                id: "settings.dictionary.skipsTranslation",
                isOn: $draft.dictionarySkipsTranslation,
                onChange: save
            )
            SettingsRowDivider()
            SettingsRow(title: L.pick("Word Limit", "词数上限"), id: "settings.dictionary.maxWords") {
                Picker(L.pick("Word Limit", "词数上限"), selection: $draft.dictionaryMaxWords) {
                    ForEach(1...4, id: \.self) { value in
                        Text("\(value)").tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 140)
                .onChange(of: draft.dictionaryMaxWords) { save() }
            }
        }
    }
}
