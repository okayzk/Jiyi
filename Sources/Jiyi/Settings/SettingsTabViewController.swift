import AppKit

/// Grows or shrinks the window to the chosen pane, keeping the title bar
/// where it is, as the system's settings windows do.
final class SettingsTabViewController: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        fitWindowToSelectedPane(animated: view.window?.isVisible ?? false)
    }

    /// A pane's SwiftUI content changed height (rows appearing, the scroll
    /// cap engaging): follow it.
    override func preferredContentSizeDidChange(for viewController: NSViewController) {
        super.preferredContentSizeDidChange(for: viewController)
        guard tabViewItems.indices.contains(selectedTabViewItemIndex),
              tabViewItems[selectedTabViewItemIndex].viewController === viewController else { return }
        fitWindowToSelectedPane(animated: view.window?.isVisible ?? false)
    }

    func fitWindowToSelectedPane(animated: Bool) {
        guard tabViewItems.indices.contains(selectedTabViewItemIndex),
              let window = view.window,
              let controller = tabViewItems[selectedTabViewItemIndex].viewController else { return }
        // The title names the pane, as in the system's settings windows.
        window.title = tabViewItems[selectedTabViewItemIndex].label
        var size = controller.preferredContentSize
        if size.width < 1 || size.height < 1 {
            size = controller.view.fittingSize
        }
        guard size.width > 1, size.height > 1 else { return }
        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)
        guard frame != window.frame else { return }
        window.setFrame(frame, display: true, animate: animated)
    }
}
