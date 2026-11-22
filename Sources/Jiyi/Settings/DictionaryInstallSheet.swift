import AppKit
import SwiftUI

/// How to install the macOS English-Chinese dictionary, which only
/// Dictionary.app can do. The settings row checks again on its own when the
/// user comes back.
struct DictionaryInstallSheet: View {
    var onDone: () -> Void

    var body: some View {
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
                step(1, L.pick("Open Dictionary.app.", "打开 Dictionary.app。"))
                step(2, L.pick("Choose Dictionary → Settings (⌘,).", "选择 Dictionary → 设置（⌘,）。"))
                step(3, L.pick(
                    "Select or download 牛津英汉汉英词典 (Simplified Chinese - English).",
                    "勾选或下载「牛津英汉汉英词典」（Simplified Chinese - English）。"
                ))
            }
            .font(.system(size: 12))

            HStack {
                Button(L.pick("Open Dictionary", "打开 Dictionary"), action: openDictionaryApp)
                Spacer()
                Button(L.pick("Done", "完成"), action: onDone)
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
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Dictionary") else { return }
        NSWorkspace.shared.open(url)
    }
}
