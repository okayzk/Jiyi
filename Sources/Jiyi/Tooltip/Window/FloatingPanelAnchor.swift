// Modified by Targo contributors.
import AppKit

/// Where the live tooltip opens.
enum FloatingPanelAnchor {
    case mouse
    case point(NSPoint)
    case rect(NSRect)
    /// Exact top-left placement, used when a pinned note returns to the
    /// live tooltip so it doesn't jump to a computed side of an anchor.
    case topLeft(NSPoint)
}
