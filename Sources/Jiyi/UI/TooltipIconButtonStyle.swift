import SwiftUI

/// Icon buttons in the tooltip footer: a quiet glyph that gains a rounded
/// backing under the pointer and dims while pressed, so each one reads as a
/// button without drawing a bezel around every icon.
struct TooltipIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TooltipIconButtonBody(configuration: configuration)
    }
}

private struct TooltipIconButtonBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        configuration.label
            .foregroundStyle(hovering && isEnabled ? .primary : .secondary)
            .frame(width: 24, height: 24)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (hovering ? 0.08 : 0)))
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
