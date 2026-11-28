import AppKit

/// A vector template, drawn at the screen's scale and tinted by the menu bar.
enum StatusBarGlyph {
    static func image() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            let context = NSGraphicsContext.current!.cgContext
            context.saveGState()
            defer { context.restoreGState() }
            // Center the Composer goose alone in the 18 pt slot, without its bubble.
            context.translateBy(x: rect.midX, y: rect.midY)
            context.scaleBy(x: rect.width / 104, y: rect.height / 104)
            context.translateBy(x: -131, y: -129)
            NSColor.black.setFill()

            let goose = NSBezierPath()
            goose.move(to: NSPoint(x: 79, y: 144))
            curve(goose, 99,143, 111,138, 120,129)
            curve(goose, 115,116, 105,98, 91,84)
            curve(goose, 117,91, 134,102, 146,118)
            curve(goose, 154,115, 161,105, 170,103)
            curve(goose, 175,102, 179,104, 183,106)
            curve(goose, 171,109, 166,117, 158,127)
            curve(goose, 152,135, 146,139, 139,142)
            curve(goose, 136,155, 126,167, 112,174)
            curve(goose, 117,161, 119,152, 118,146)
            curve(goose, 104,149, 91,149, 79,144)
            goose.close()
            goose.fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func curve(_ p: NSBezierPath, _ x1: CGFloat, _ y1: CGFloat,
                              _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        p.curve(to: NSPoint(x: x, y: y), controlPoint1: NSPoint(x: x1, y: y1), controlPoint2: NSPoint(x: x2, y: y2))
    }
}
