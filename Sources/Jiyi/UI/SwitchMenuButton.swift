import AppKit
import SwiftUI

/// Switch a result's service or a dictionary card's source: an ordinary
/// tooltip icon button that pops a native menu beneath itself. A SwiftUI
/// `Menu` would draw its label in the control tint and ignore the tooltip
/// button style.
struct SwitchMenuButton<Target: Hashable>: View {
    let switchTargets: [Target]
    let onSwitch: (Target) -> Void
    /// "All Others" at the end of the menu, for translation services.
    var onAddAll: (() -> Void)? = nil
    let displayName: (Target) -> String
    /// What is shown now; the arrows turn when it changes.
    var current: Target? = nil
    var title = L.pick("Switch or add services", "切换或添加翻译服务")
    var accessibilityID = "tooltip.switchService"

    @State private var anchor = SwitchMenuAnchor()

    var body: some View {
        Button {
            anchor.popUp(makeMenu())
        } label: {
            ResultGlyph(systemName: "arrow.left.arrow.right", motion: .swap, turnsOn: current.map(AnyHashable.init))
        }
        .buttonStyle(TooltipIconButtonStyle())
        .background(SwitchMenuAnchorView(anchor: anchor))
        .help(title)
        .accessibilityLabel(title)
        .accessibilityIdentifier(accessibilityID)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for target in switchTargets {
            menu.addItem(SwitchMenuItem(title: displayName(target)) { onSwitch(target) })
        }
        if let onAddAll {
            menu.addItem(.separator())
            menu.addItem(SwitchMenuItem(title: L.pick("All Others", "所有其他服务"), handler: onAddAll))
        }
        return menu
    }
}

/// The AppKit view behind the button, which the menu pops up from.
private final class SwitchMenuAnchor {
    weak var view: NSView?

    func popUp(_ menu: NSMenu) {
        guard let view else { return }
        let y = view.isFlipped ? view.bounds.height + 2 : -2
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: y), in: view)
    }
}

private struct SwitchMenuAnchorView: NSViewRepresentable {
    let anchor: SwitchMenuAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

/// A menu item that runs a closure; the menu keeps it alive while open.
private final class SwitchMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// Runs after the menu and the button's click have finished: a switch
    /// made while they were still being handled lost its animation (the
    /// arrows didn't turn).
    @objc private func run() {
        let handler = handler
        DispatchQueue.main.async(execute: handler)
    }
}
