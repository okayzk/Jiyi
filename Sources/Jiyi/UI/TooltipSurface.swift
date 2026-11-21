import SwiftUI

/// The tooltip and pinned-note chrome: rounded content on the AppKit glass
/// backdrop. The window draws the shadow (`hasShadow`), as Kamira's toolbar
/// does, so nothing here needs room around the shape.
struct TooltipSurface: ViewModifier {
    static let cornerRadius: CGFloat = 16

    /// Pinned notes carry an accent edge so they stay distinct from the live
    /// tooltip.
    var accentBorder = false

    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
        content
            .clipShape(shape)
            .background(TooltipGlassView(cornerRadius: Self.cornerRadius))
            .overlay {
                if accentBorder {
                    shape.strokeBorder(
                        Color.accentColor.opacity(contrast == .increased ? 0.9 : 0.45),
                        lineWidth: contrast == .increased ? 1.5 : 1
                    )
                } else if contrast == .increased || !TooltipGlassView.usesLiquidGlass {
                    // Liquid Glass draws its own edge; the legacy material and
                    // Increase Contrast need a visible one.
                    shape.strokeBorder(
                        Color.primary.opacity(contrast == .increased ? 0.5 : 0.12),
                        lineWidth: contrast == .increased ? 1 : 0.5
                    )
                }
            }
    }
}
