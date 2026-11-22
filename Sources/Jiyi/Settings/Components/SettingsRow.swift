import SwiftUI

/// Standard row: title (and an optional line of explanation) on the left,
/// the control on the right. `id` becomes the control's accessibility
/// identifier, so scripts and assistive apps find it in either language.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var id: String? = nil
    var dimmed: Bool = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SettingsStyle.rowTitleFont)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(SettingsStyle.rowSubtitleFont)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
                .accessibilityID(id)
        }
        .padding(.vertical, SettingsStyle.rowVerticalPadding)
        .frame(minHeight: SettingsStyle.rowMinHeight)
        .opacity(dimmed ? SettingsStyle.disabledOpacity : 1)
        .disabled(dimmed)
    }
}
