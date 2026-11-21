import AppKit
import SwiftUI

/// Every small result control (switch, collapse, copy) renders through this
/// style. SF Symbols share an optical scale at a given point size, so glyphs
/// keep their natural size inside a common hit area instead of being forced
/// into one square, which made the tall glyphs look thinner.
enum ResultIconStyle {
    static let nsTint: NSColor = .secondaryLabelColor
    static let tint = Color(nsColor: nsTint)

    /// Hit area around a glyph of `pointSize`.
    static func hit(for pointSize: CGFloat) -> CGFloat {
        max(18, (pointSize * 1.7).rounded())
    }

    /// Outline-heavy glyphs (the pushpin, the copy documents) read lighter
    /// than xmark / chevron at the same weight, so only those get bolder.
    static func weight(for name: String) -> NSFont.Weight {
        needsHeavierStroke(name) ? .semibold : .medium
    }

    static func fontWeight(for name: String) -> Font.Weight {
        needsHeavierStroke(name) ? .semibold : .medium
    }

    private static func needsHeavierStroke(_ name: String) -> Bool {
        switch name {
        case "pin", "pin.slash", "doc.on.doc", "checkmark":
            return true
        default:
            return false
        }
    }

    /// The AppKit switch button uses the same symbol configuration as the
    /// SwiftUI glyphs, so its icon can't drift in size or weight.
    static func image(_ name: String, pointSize: CGFloat) -> NSImage? {
        let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight(for: name))
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration)
        image?.isTemplate = true
        return image
    }
}
