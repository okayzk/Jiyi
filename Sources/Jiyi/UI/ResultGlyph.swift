import SwiftUI

/// One tooltip control glyph, sized from the typography with its optical
/// correction (see `ResultIconStyle`). Without a `tint` it takes the colour
/// of its button style, which brightens it under the pointer. Changing
/// `systemName` cross-fades the symbol (copy → checkmark, outline → filled)
/// unless `replacesSymbol` is off; changing `tilt` turns it with a spring
/// (the pin leans once pinned).
struct ResultGlyph: View {
    /// A small turn, by default the moment the button is pressed (see
    /// `turnsOn`). The glyphs that use it look the same after the turn, so
    /// it reads as motion, not change.
    enum Motion {
        case none
        /// A quarter turn: the settings gear.
        case spin
        /// A half turn: the two switch arrows trade places.
        case swap

        var step: Double {
            switch self {
            case .none: return 0
            case .spin: return 90
            case .swap: return 180
            }
        }
    }

    let systemName: String
    var tint: Color? = nil
    var motion: Motion = .none
    /// Resting angle in degrees.
    var tilt: Double = 0
    /// When set, `motion` plays each time this value changes instead of on
    /// press (the switch arrows turn when the service actually changes).
    var turnsOn: AnyHashable? = nil
    /// Off for a glyph whose filled state should only lean, not pulse.
    var replacesSymbol = true
    /// A filled glyph in the primary colour that bounces once on arrival, for
    /// a control that appears where the user isn't looking.
    var isProminent = false

    @Environment(\.tooltipTypography) private var typography
    @Environment(\.tooltipButtonPressed) private var pressed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0
    @State private var arrived = false

    var body: some View {
        Image(systemName: systemName)
            .font(.system(
                size: typography.glyphSize * ResultIconStyle.opticalScale(for: systemName),
                weight: ResultIconStyle.weight
            ))
            .symbolRenderingMode(isProminent ? .hierarchical : .monochrome)
            .foregroundStyle(tint.map(AnyShapeStyle.init) ?? (isProminent ? AnyShapeStyle(.primary) : AnyShapeStyle(.foreground)))
            .contentTransition(replacesSymbol ? .symbolEffect(.replace) : .identity)
            .symbolEffect(.bounce, value: arrived)
            .rotationEffect(.degrees(angle + tilt))
            .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6), value: tilt)
            .onChange(of: pressed) { _, isPressed in
                if isPressed, turnsOn == nil { turn() }
            }
            .onChange(of: turnsOn) { turn() }
            .onAppear {
                if isProminent, !reduceMotion { arrived = true }
            }
    }

    private func turn() {
        guard motion.step != 0, !reduceMotion else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) {
            angle += motion.step
        }
    }
}
