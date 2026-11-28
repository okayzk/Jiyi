// Modified by Targo contributors.
import SwiftUI

/// Every icon button in the tooltip: a quiet glyph that brightens and gains
/// a rounded backing under the pointer and darkens while pressed, so each
/// reads as a button without a bezel around every icon.
struct TooltipIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        TooltipIconButtonBody(configuration: configuration)
    }
}

private struct TooltipButtonPressedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a tooltip icon button while it is pressed, so its glyph
    /// can play a click motion (see `ResultGlyph.Motion`).
    var tooltipButtonPressed: Bool {
        get { self[TooltipButtonPressedKey.self] }
        set { self[TooltipButtonPressedKey.self] = newValue }
    }
}

private struct TooltipIconButtonBody: View {
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.tooltipTypography) private var typography
    @State private var hovering = false

    var body: some View {
        let hit = ResultIconStyle.hit(for: typography.glyphSize)
        configuration.label
            .foregroundStyle(hovering && isEnabled ? .primary : .secondary)
            .frame(width: hit, height: hit)
            .background(
                RoundedRectangle(cornerRadius: hit * 0.3, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (hovering ? 0.08 : 0)))
            )
            .environment(\.tooltipButtonPressed, configuration.isPressed)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { hovering = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
