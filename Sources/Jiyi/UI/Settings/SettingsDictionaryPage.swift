import AppKit
import SwiftUI

/// Dictionary: the switch, source status with the macOS dictionary guide,
/// and which selections are looked up.
struct SettingsDictionaryPage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void

    @State private var systemHealth: ProviderHealth = .unknown
    @State private var systemDictionaryName: String?
    @State private var showDownloadSheet = false
    @State private var testTask: Task<Void, Never>?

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
                sourceSection
                lookupSection
            }
            .disabled(!draft.dictionaryEnabled)
            .opacity(draft.dictionaryEnabled ? 1 : SettingsStyle.disabledOpacity)
        }
        .onAppear { testSystemDictionary() }
        .onDisappear { testTask?.cancel() }
        .sheet(isPresented: $showDownloadSheet) {
            downloadSheet
        }
    }

    private var sourceSection: some View {
        SettingsSection(
            title: L.pick("Sources", "来源"),
            footer: L.pick(
                "Lookups are sent to Youdao; the macOS dictionary answers single words offline.",
                "查询词会发送到有道；单个单词可由 macOS 词典离线查询。"
            )
        ) {
            SettingsRow(
                title: L.pick("Youdao", "有道"),
                subtitle: L.pick("Online, words and phrases", "在线查询，支持单词和短语"),
                id: "settings.dictionary.youdao"
            ) {
                EmptyView()
            }
            SettingsRowDivider()
            systemDictionaryRow
        }
    }

    private var systemDictionaryRow: some View {
        SettingsRow(
            title: L.pick("macOS Dictionary", "macOS 词典"),
            subtitle: systemSubtitle,
            id: "settings.dictionary.system"
        ) {
            HStack(spacing: 8) {
                ProviderHealthIndicator(health: systemHealth)
                Button(L.pick("Test", "测试")) {
                    testSystemDictionary()
                }
                .disabled(systemHealth == .checking)
                Button(L.pick("Install…", "安装…")) {
                    showDownloadSheet = true
                }
            }
        }
    }

    private var systemSubtitle: String {
        switch systemHealth {
        case .unknown:
            return L.pick("Not checked yet", "尚未检测")
        case .checking:
            return L.pick("Checking…", "检测中…")
        case .reachable:
            return systemDictionaryName ?? L.pick("Installed", "已安装")
        case .unreachable:
            return L.pick("English-Chinese dictionary not installed", "未安装英汉词典")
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

    // MARK: - System dictionary test / download guide

    private func testSystemDictionary() {
        testTask?.cancel()
        systemHealth = .checking
        testTask = Task { @MainActor in
            await Task.yield()
            let name = AppleDictionaryService.shared.installedDictionaryName()
            guard !Task.isCancelled else { return }
            if let name {
                systemDictionaryName = name
                systemHealth = .reachable
            } else {
                systemDictionaryName = nil
                systemHealth = .unreachable("Dictionary not installed")
            }
        }
    }

    private var downloadSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.pick("Download the system dictionary", "下载系统词典"))
                .font(.system(size: 14, weight: .semibold))

            Text(L.pick(
                "macOS dictionaries are managed by Dictionary.app. If the English-Chinese dictionary is missing:",
                "macOS 词典由 Dictionary.app 管理。如果没有英汉词典："
            ))
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 7) {
                step(1, L.pick(
                    "Open Dictionary.app.",
                    "打开 Dictionary.app。"
                ))
                step(2, L.pick(
                    "Choose Dictionary → Settings (⌘,).",
                    "选择 Dictionary → 设置（⌘,）。"
                ))
                step(3, L.pick(
                    "Select or download 牛津英汉汉英词典 (Simplified Chinese - English).",
                    "勾选或下载「牛津英汉汉英词典」（Simplified Chinese - English）。"
                ))
                step(4, L.pick(
                    "Return here and press Test.",
                    "回到这里点「测试」。"
                ))
            }
            .font(.system(size: 12))

            HStack {
                Button(L.pick("Open Dictionary", "打开 Dictionary")) {
                    openDictionaryApp()
                }
                Spacer()
                Button(L.pick("Done", "完成")) {
                    showDownloadSheet = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 340)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Text("\(number).")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 14, alignment: .trailing)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openDictionaryApp() {
        guard let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: "com.apple.Dictionary"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}
