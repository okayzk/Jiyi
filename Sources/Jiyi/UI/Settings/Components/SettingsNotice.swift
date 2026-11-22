import SwiftUI

/// Note under a group (`.info`) or a highlighted warning (`.warning`).
struct SettingsNotice: View {
    enum Style {
        case info
        case warning
    }

    let text: String
    var title: String? = nil
    var style: Style = .info

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: style == .warning ? "exclamationmark.triangle.fill" : "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(style == .warning ? Color.orange : Color.secondary)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if let title {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                Text(text)
                    .font(SettingsStyle.bodyFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsStyle.groupInset)
        .padding(.vertical, style == .warning ? 10 : 0)
        .background {
            if style == .warning {
                RoundedRectangle(cornerRadius: SettingsStyle.groupCornerRadius, style: .continuous)
                    .fill(Color.orange.opacity(0.10))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
