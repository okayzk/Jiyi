// Modified by Targo contributors.
import SwiftUI

/// Appearance: everything about how Targo looks, from the interface language
/// to how the translation window lays out its results.
struct SettingsAppearancePage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void

    var body: some View {
        SettingsPage {
            SettingsSection {
                SettingsRow(title: L.pick("Interface Language", "界面语言"), id: "settings.appearance.uiLanguage") {
                    Picker(L.pick("Interface Language", "界面语言"), selection: $draft.uiLanguage) {
                        Text(L.pick("System", "跟随系统")).tag(UILanguage.auto)
                        Text("English").tag(UILanguage.english)
                        Text("中文").tag(UILanguage.chinese)
                    }
                    .labelsHidden()
                    .frame(width: SettingsStyle.pickerWidth)
                    .onChange(of: draft.uiLanguage) { save() }
                }
                SettingsRowDivider()
                SettingsRow(title: L.pick("Appearance", "外观"), id: "settings.appearance.mode") {
                    Picker(L.pick("Appearance", "外观"), selection: $draft.appearanceMode) {
                        Text(L.pick("System", "跟随系统")).tag(AppearanceMode.auto)
                        Text(L.pick("Light", "浅色")).tag(AppearanceMode.light)
                        Text(L.pick("Dark", "深色")).tag(AppearanceMode.dark)
                    }
                    .labelsHidden()
                    .frame(width: SettingsStyle.pickerWidth)
                    .onChange(of: draft.appearanceMode) { save() }
                }
            }
            SettingsSection(title: L.pick("Translation Window", "翻译窗口")) {
                textSizeRow
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Always Show Original", "总是显示原文"),
                    subtitle: L.pick("Otherwise click Original to show it.", "关闭时点「原文」展开。"),
                    id: "settings.appearance.alwaysShowSource",
                    isOn: $draft.alwaysShowSource,
                    onChange: save
                )
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Fold Other Results by Default", "默认折叠其他结果"),
                    subtitle: L.pick("Each translation starts with only the main result.", "每次翻译先只显示主结果。"),
                    id: "settings.appearance.foldOtherResults",
                    isOn: $draft.foldsOtherResults,
                    onChange: save
                )
            }
        }
    }

    /// Point sizes are shown as numbers on purpose: the setting exists so
    /// the right size can be picked by trying them.
    private var textSizeRow: some View {
        SettingsRow(title: L.pick("Text Size", "文字大小"), id: "settings.appearance.textSize") {
            Picker(L.pick("Text Size", "文字大小"), selection: $draft.tooltipTextSize) {
                ForEach(textSizes, id: \.self) { size in
                    Text(textSizeLabel(size)).tag(size)
                }
            }
            .labelsHidden()
            .frame(width: SettingsStyle.pickerWidth)
            .onChange(of: draft.tooltipTextSize) { save() }
        }
    }

    private var textSizes: [Double] {
        let range = AppConfiguration.tooltipTextSizeRange
        return Array(stride(from: range.lowerBound, through: range.upperBound, by: 1))
    }

    private func textSizeLabel(_ size: Double) -> String {
        let points = "\(Int(size)) pt"
        guard size == AppConfiguration.defaultTooltipTextSize else { return points }
        return L.pick("\(points) (Default)", "\(points)（默认）")
    }
}
