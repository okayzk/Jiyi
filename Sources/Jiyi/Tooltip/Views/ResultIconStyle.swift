import SwiftUI

/// The look shared by every icon button in the tooltip (header, result
/// controls, switch menu): one weight, one hit area, and per-glyph optical
/// sizes so glyphs of different shapes read as the same size.
///
/// Idle controls use outline glyphs; a control that is on (pinned, speaking,
/// explanation shown) switches to the filled glyph, the way macOS marks state.
enum ResultIconStyle {
    static let weight: Font.Weight = .regular

    /// How far a group of icon buttons reaches past the content's trailing
    /// edge, so the last glyph, not its hover backing, sits on that edge.
    /// The header, result rows and the dictionary card all use it, so their
    /// icons form one column.
    static let trailingOutset: CGFloat = 6

    /// Hit area (and hover backing) around a glyph of `pointSize`.
    static func hit(for pointSize: CGFloat) -> CGFloat {
        max(22, (pointSize * 1.85).rounded())
    }

    /// SF Symbols at one point size still differ in apparent size: wide or
    /// heavy shapes look bigger than tall thin ones. These factors even out
    /// the glyphs the tooltip uses; anything unlisted renders at 1.
    static func opticalScale(for name: String) -> CGFloat {
        switch name {
        case "arrow.left.arrow.right": return 0.92
        case "xmark": return 0.85
        case "checkmark": return 0.9
        case "pin.fill", "speaker.wave.2.fill": return 0.96
        case "xmark.circle.fill": return 1.08
        default: return 1
        }
    }
}
