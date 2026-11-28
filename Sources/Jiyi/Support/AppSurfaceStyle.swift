// Modified by Targo contributors.
import AppKit
import SwiftUI

/// The material policy for custom surfaces. Standard AppKit/SwiftUI controls
/// keep their system appearance; light/dark mode is independent of material.
enum AppSurfaceStyle {
    case classic, liquidGlass

    static let current: Self = {
        #if compiler(>=6.2)
        if #available(macOS 26, *), ProcessInfo.processInfo.environment["\(Branding.environmentPrefix)_FORCE_LEGACY_SURFACE"] != "1" {
            return .liquidGlass
        }
        #endif
        return .classic
    }()

    func needsOutline(contrast: ColorSchemeContrast) -> Bool {
        self == .classic || contrast == .increased
    }

    func floatingBackdrop(cornerRadius: CGFloat) -> some View {
        FloatingBackdrop(style: self, cornerRadius: cornerRadius)
    }

    @ViewBuilder func annotationBackdrop<S: Shape>(in shape: S) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), self == .liquidGlass {
            Color.clear.glassEffect(.regular, in: shape)
        } else {
            shape.fill(.regularMaterial)
        }
        #else
        shape.fill(.regularMaterial)
        #endif
    }

    private struct FloatingBackdrop: NSViewRepresentable {
        let style: AppSurfaceStyle
        let cornerRadius: CGFloat

        func makeNSView(context: Context) -> NSView {
            #if compiler(>=6.2)
            if #available(macOS 26, *), style == .liquidGlass {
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

        func updateNSView(_ view: NSView, context: Context) {
            #if compiler(>=6.2)
            if #available(macOS 26, *), let glass = view as? NSGlassEffectView {
                glass.cornerRadius = cornerRadius
                return
            }
            #endif
            view.layer?.cornerRadius = cornerRadius
        }
    }
}
