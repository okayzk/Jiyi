import SwiftUI

/// The submit button's symbol in a `SourceBox` footer.
struct SourceBoxSymbol: View {
    let systemName: String
    var isEnabled = true

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: typography.base + 3))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary)
    }
}
