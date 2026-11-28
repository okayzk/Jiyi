// Modified by Targo contributors.
import SwiftUI

/// Keeps the edge above interactive content and the material behind it.
struct TooltipGlassView<Content: View>: View {
    let cornerRadius: CGFloat
    let accentBorder: Bool
    let content: Content
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .clipShape(shape)
            .background(AppSurfaceStyle.current.floatingBackdrop(cornerRadius: cornerRadius))
            .overlay {
                if accentBorder {
                    shape.strokeBorder(Color.accentColor.opacity(contrast == .increased ? 0.9 : 0.45),
                                       lineWidth: contrast == .increased ? 1.5 : 1)
                } else if AppSurfaceStyle.current.needsOutline(contrast: contrast) {
                    shape.strokeBorder(Color.primary.opacity(contrast == .increased ? 0.5 : 0.12),
                                       lineWidth: contrast == .increased ? 1 : 0.5)
                }
            }
    }
}
