import SwiftUI

/// Advanced: screenshot OCR, the translation cache with its stats, and
/// restoring the defaults.
struct SettingsAdvancedPage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void
    var debouncedSave: () -> Void
    var resetToDefaults: () -> Void

    @ObservedObject private var cache = TranslationCache.shared
    @ObservedObject private var stats = TranslationStats.shared
    @State private var confirmingReset = false

    var body: some View {
        SettingsPage {
            ocrSection
            cacheSection
            SettingsSection(title: L.pick("Stats", "统计")) {
                SettingsStatsSection(cache: cache, stats: stats, embedded: true)
            }
            Button(L.pick("Restore Defaults…", "恢复默认设置…")) {
                confirmingReset = true
            }
            .accessibilityIdentifier("settings.advanced.reset")
            .confirmationDialog(
                L.pick("Restore all settings to their defaults?", "把所有设置恢复为默认值？"),
                isPresented: $confirmingReset
            ) {
                Button(L.pick("Restore Defaults", "恢复默认"), role: .destructive, action: resetToDefaults)
            } message: {
                Text(L.pick(
                    "The AI endpoint, key and models are kept.",
                    "AI 接口地址、Key 和模型会保留。"
                ))
            }
        }
    }

    // MARK: - Screenshot OCR

    private var ocrSection: some View {
        SettingsSection(
            title: L.pick("Screenshot", "截图"),
            footer: L.pick(
                "Without OCR, screenshots go to the AI screenshot model.",
                "关闭 OCR 时，截图直接发给 AI 截图模型。"
            )
        ) {
            SettingsToggleRow(
                title: L.pick("Recognize Text on This Mac (OCR)", "在本机识别文字（OCR）"),
                id: "settings.advanced.ocr",
                isOn: $draft.screenshotUseVisionOCR,
                onChange: save
            )
            SettingsRowDivider()
            ocrLanguagesRow
                .opacity(draft.screenshotUseVisionOCR ? 1 : SettingsStyle.disabledOpacity)
                .disabled(!draft.screenshotUseVisionOCR)
        }
    }

    /// Selected languages render as removable chips; the "+" menu offers the
    /// rest. Chip order is recognition priority.
    private var ocrLanguagesRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.pick("Recognition Languages", "识别语言"))
                .font(SettingsStyle.rowTitleFont)
            FlowLayoutWrapping(spacing: 6, runSpacing: 6) {
                ForEach(draft.ocrLanguages, id: \.self) { code in
                    LanguageChip(
                        name: displayName(for: code),
                        code: code,
                        // The last language can't be removed: Vision would
                        // recognise nothing.
                        onRemove: draft.ocrLanguages.count > 1 ? { removeOCRLanguage(code) } : nil
                    )
                }
                addLanguageMenu
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.advanced.ocrLanguages")
    }

    private var addLanguageMenu: some View {
        let unselected = VisionOCRService.supportedLanguages
            .filter { !draft.ocrLanguages.contains($0.code) }
        return Menu {
            ForEach(unselected) { language in
                Button(language.displayName) {
                    draft.ocrLanguages.append(language.code)
                    save()
                }
            }
        } label: {
            Label(L.pick("Add", "添加"), systemImage: "plus")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(unselected.isEmpty)
        .accessibilityLabel(L.pick("Add recognition language", "添加识别语言"))
        .accessibilityIdentifier("settings.advanced.ocrLanguages.add")
    }

    private func displayName(for code: String) -> String {
        VisionOCRService.supportedLanguages.first(where: { $0.code == code })?.displayName ?? code
    }

    private func removeOCRLanguage(_ code: String) {
        draft.ocrLanguages.removeAll { $0 == code }
        save()
    }

    // MARK: - Cache

    private var cacheSection: some View {
        SettingsSection(title: L.pick("Cache", "缓存")) {
            SettingsToggleRow(
                title: L.pick("Cache Translations", "缓存翻译结果"),
                id: "settings.advanced.cache",
                isOn: $draft.cacheEnabled,
                onChange: save
            )
            SettingsRowDivider()
            numberRow(
                title: L.pick("Days to Keep", "保留天数"),
                id: "settings.advanced.cacheDays",
                value: $draft.cacheTTLDays,
                range: 1...365
            )
            SettingsRowDivider()
            numberRow(
                title: L.pick("Maximum Entries", "最多条数"),
                id: "settings.advanced.cacheEntries",
                value: $draft.cacheMaxEntries,
                range: 100...50000
            )
        }
    }

    private func numberRow(
        title: String,
        id: String,
        value: Binding<Int>,
        range: ClosedRange<Int>
    ) -> some View {
        SettingsRow(title: title, id: id, dimmed: !draft.cacheEnabled) {
            TextField(title, value: value, format: .number)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .accessibilityLabel(title)
                .multilineTextAlignment(.trailing)
                .frame(width: SettingsStyle.numberFieldWidth)
                .onChange(of: value.wrappedValue) { _, newValue in
                    let clamped = min(max(newValue, range.lowerBound), range.upperBound)
                    if clamped != newValue { value.wrappedValue = clamped }
                    debouncedSave()
                }
        }
    }
}
