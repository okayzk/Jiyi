// Modified by Targo contributors.
import SwiftUI

/// Rows on one rounded backing. The title, when a group needs one to be
/// understood, sits above the backing; the footer explains the group below it.
struct SettingsSection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(SettingsStyle.sectionTitleFont)
                    .foregroundStyle(.secondary)
                    .padding(.leading, SettingsStyle.groupInset)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, SettingsStyle.groupInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SettingsStyle.groupCornerRadius, style: .continuous)
                    .fill(Color(nsColor: .quaternarySystemFill))
            )
            if let footer {
                Text(footer)
                    .font(SettingsStyle.rowSubtitleFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsStyle.groupInset)
            }
        }
    }
}
