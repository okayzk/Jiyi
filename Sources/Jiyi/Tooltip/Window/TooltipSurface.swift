// Modified by Targo contributors.
import SwiftUI

/// Clips the content to the floating panel; the panel itself supplies its shadow.
struct TooltipSurface: ViewModifier {
    static let cornerRadius: CGFloat = 16
    var accentBorder = false

    func body(content: Content) -> some View {
        TooltipGlassView(cornerRadius: Self.cornerRadius, accentBorder: accentBorder, content: content)
    }
}
