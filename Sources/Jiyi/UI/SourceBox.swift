import SwiftUI

/// The box the original lives in, both while reading it and while editing
/// it: same backing, insets and minimum height, with a footer line at the
/// bottom-right (how to use it, plus the submit button while editing).
/// Opening the editor from the original therefore keeps the box in place.
struct SourceBox<Content: View, Footer: View>: View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            content()
                .frame(minHeight: typography.scaled(44), alignment: .topLeading)
            HStack(spacing: 6) {
                Spacer(minLength: 0)
                footer()
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 6)
        .padding(.top, 6)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        // The box reaches closer to the window edge than text does: its own
        // backing already gives the text room.
        .padding(.horizontal, -6)
    }
}
