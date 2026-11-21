import SwiftUI

/// Sheet for editing one AI prompt. Edits stay local until Done, so closing
/// with Cancel leaves the saved prompt untouched.
struct PromptEditorSheet: View {
    let title: String
    let note: String
    let defaultText: String
    let initialText: String
    var onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            Text(note)
                .font(SettingsStyle.rowSubtitleFont)
                .foregroundStyle(.secondary)
            TextEditor(text: $text)
                .font(.system(size: 12, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                )
                .frame(height: 300)
                .accessibilityLabel(title)
            HStack {
                Button(L.pick("Restore Default", "恢复默认")) {
                    text = defaultText
                }
                .disabled(text == defaultText)
                Spacer()
                Button(L.pick("Cancel", "取消")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(L.pick("Done", "完成")) {
                    onSave(text)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear { text = initialText }
    }
}
