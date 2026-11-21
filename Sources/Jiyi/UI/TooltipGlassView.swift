import AppKit
import SwiftUI

/// The tooltip's backdrop, drawn by AppKit: native Liquid Glass
/// (`NSGlassEffectView`) on macOS 26+, the `.popover` material before that.
/// It lives in the SwiftUI tree as a background, so it follows the visible
/// chrome frame by frame while the window itself keeps a stable size.
struct TooltipGlassView: NSViewRepresentable {
    let cornerRadius: CGFloat

    /// `JIYI_FORCE_LEGACY_SURFACE=1` previews the pre-26 material on a new
    /// system.
    static let forcesLegacySurface = ProcessInfo.processInfo.environment["JIYI_FORCE_LEGACY_SURFACE"] == "1"

    static var usesLiquidGlass: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            return !forcesLegacySurface
        }
        #endif
        return false
    }

    func makeNSView(context: Context) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), Self.usesLiquidGlass {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            return glass
        }
        #endif
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = cornerRadius
        effect.layer?.cornerCurve = .continuous
        effect.layer?.masksToBounds = true
        return effect
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), let glass = nsView as? NSGlassEffectView {
            glass.cornerRadius = cornerRadius
            return
        }
        #endif
        nsView.layer?.cornerRadius = cornerRadius
    }
}
