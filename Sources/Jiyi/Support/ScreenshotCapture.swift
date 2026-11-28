// Modified by Targo contributors.
import AppKit

struct ScreenshotCapture {
    var imageData: Data
    /// Mouse location at the moment `screencapture -i` exited — typically
    /// the bottom-right corner of the user's drag for a "natural"
    /// left-to-right top-to-bottom selection.
    var anchorPoint: NSPoint
    /// Best-effort reverse-engineered rect of the captured region in
    /// global screen coordinates (top-left origin in our usage). May be
    /// nil if we couldn't decode the image dimensions. When non-nil, the
    /// tooltip can use it to position itself adjacent to the source
    /// instead of just floating off the mouse position.
    var recognisedRect: NSRect?
    /// Path the capture was saved to (for diagnostics). Always
    /// `/tmp/jiyi-last-screenshot.png` so the user can inspect what was
    /// actually sent to the model.
    var savedPath: String
}
