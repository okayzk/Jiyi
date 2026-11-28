// Modified by Targo contributors.
import SwiftUI

/// A failed result row: what went wrong, and the detail when there is one.
/// Shared by the API rows and the AI block so both read the same.
struct SegmentFailureView: View {
    let error: DisplayError

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: typography.iconSize, weight: .semibold))
                .foregroundStyle(.red.opacity(0.85))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(error.title)
                    .font(typography.detail)
                    .foregroundStyle(.primary)
                if let message = error.message {
                    Text(message)
                        .font(typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .help(error.message ?? error.title)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L.pick("Failed: \(error.title)", "失败：\(error.title)"))
    }
}
