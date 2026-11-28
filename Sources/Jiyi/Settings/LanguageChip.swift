// Modified by Targo contributors.
import SwiftUI

/// Small removable pill used to display selected OCR languages. Reads as a
/// chip / tag — recognisable from countless modern settings UIs. The ×
/// button only renders when `onRemove` is set, so callers can disable
/// removal (e.g. for the last remaining language to keep OCR functional).
struct LanguageChip: View {
    let name: String
    /// The language code, which names the remove button for scripts.
    let code: String
    let onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            Text(name)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 7, weight: .bold))
                        .frame(width: 12, height: 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.tertiary)
                .help(L.pick("Remove", "移除"))
                .accessibilityLabel(L.pick("Remove \(name)", "移除 \(name)"))
                .accessibilityIdentifier("settings.advanced.ocrLanguages.remove.\(code)")
            }
        }
        .padding(.leading, 7)
        .padding(.trailing, onRemove == nil ? 7 : 4)
        .padding(.vertical, 4)
        .background(
            Capsule(style: .continuous)
                .fill(Color.primary.opacity(0.08))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}
