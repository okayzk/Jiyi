import AppKit
import SwiftUI

/// AppKit-backed switch control. SwiftUI's `Menu` draws its label with the
/// control tint (brighter than the other header icons) and the small menu
/// font; an `NSButton` with the result tint keeps the header uniform.
struct SwitchMenuButton: NSViewRepresentable {
    let switchTargets: [TranslationProviderID]
    let onSwitch: (TranslationProviderID) -> Void
    let onAddAll: () -> Void
    var displayName: (TranslationProviderID) -> String = { $0.displayName }
    var pointSize: CGFloat = 11

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton()
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.focusRingType = .none
        button.refusesFirstResponder = true
        button.imageScaling = .scaleNone
        button.target = context.coordinator
        button.action = #selector(Coordinator.showMenu(_:))
        let title = L.pick("Switch or add services", "切换或添加翻译服务")
        button.toolTip = title
        button.setAccessibilityLabel(title)
        button.setAccessibilityIdentifier("tooltip.switchService")
        updateImage(button)
        return button
    }

    func updateNSView(_ nsView: NSButton, context: Context) {
        context.coordinator.parent = self
        updateImage(nsView)
    }

    private func updateImage(_ button: NSButton) {
        button.image = ResultIconStyle.image("arrow.left.arrow.right", pointSize: pointSize)
        button.contentTintColor = ResultIconStyle.nsTint
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject {
        var parent: SwitchMenuButton

        init(_ parent: SwitchMenuButton) {
            self.parent = parent
        }

        @objc func showMenu(_ sender: NSButton) {
            let menu = NSMenu()
            menu.autoenablesItems = false
            for target in parent.switchTargets {
                let item = NSMenuItem(
                    title: parent.displayName(target),
                    action: #selector(pickService(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = target.rawValue
                menu.addItem(item)
            }
            menu.addItem(.separator())
            let allItem = NSMenuItem(
                title: L.pick("All Others", "所有其他服务"),
                action: #selector(addAll(_:)),
                keyEquivalent: ""
            )
            allItem.target = self
            menu.addItem(allItem)

            let y = sender.isFlipped ? sender.bounds.height + 2 : -2
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: y), in: sender)
        }

        @objc private func pickService(_ sender: NSMenuItem) {
            guard let raw = sender.representedObject as? String,
                  let id = TranslationProviderID(rawValue: raw) else {
                return
            }
            parent.onSwitch(id)
        }

        @objc private func addAll(_ sender: NSMenuItem) {
            parent.onAddAll()
        }
    }
}
