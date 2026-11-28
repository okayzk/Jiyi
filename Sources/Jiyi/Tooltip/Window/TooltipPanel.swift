// Modified by Targo contributors.
import AppKit

/// The window behind the live tooltip and pinned notes. Borderless,
/// non-activating, and top-anchored: SwiftUI owns every animation, AppKit
/// just follows the reported size with the top-left corner fixed.
final class TooltipPanel: NSPanel {
    /// Key status is granted only while the editor needs to type. A key
    /// window renders Liquid Glass in its clear "active" form, and clicking
    /// the header to drag would otherwise flip the tooltip into that look.
    var allowsKeyStatus = false
    override var canBecomeKey: Bool { allowsKeyStatus }

    private var pendingShrink: DispatchWorkItem?

    static func make() -> TooltipPanel {
        let panel = TooltipPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = Branding.appName
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The system shadow follows the drawn glass, as on Kamira's toolbar.
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Dragging happens from the header strip (`WindowDragHandle`); the
        // body keeps text selection.
        panel.isMovable = true
        panel.isMovableByWindowBackground = false
        return panel
    }

    /// Ends key status after editing without hiding the window: an invisible
    /// stand-in takes key and leaves at once, so focus goes back to the app
    /// the user was in. Ordering the tooltip itself out and back in, the
    /// obvious way, made it blink.
    func relinquishKeyStatus() {
        allowsKeyStatus = false
        guard isKeyWindow else { return }
        let standIn = KeyStandIn(
            contentRect: NSRect(x: frame.minX, y: frame.minY, width: 1, height: 1),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        standIn.alphaValue = 0
        standIn.isReleasedWhenClosed = false
        standIn.makeKeyAndOrderFront(nil)
        standIn.orderOut(nil)
    }

    /// Put the caret in the editor once the panel is key. SwiftUI's focus
    /// state alone loses the race with the panel becoming key, which left
    /// the editor needing a second click.
    func focusEditor() {
        // Twice deferred: once for SwiftUI to insert the editor, once for
        // AppKit to finish making the panel key.
        DispatchQueue.main.async { [weak self] in
            DispatchQueue.main.async {
                guard let self, self.isKeyWindow || self.allowsKeyStatus,
                      let textView = self.contentView.flatMap(Self.firstTextView(in:)) else { return }
                self.makeFirstResponder(textView)
                let end = (textView.string as NSString).length
                textView.setSelectedRange(NSRange(location: end, length: 0))
            }
        }
    }

    private static func firstTextView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView, textView.isEditable { return textView }
        for subview in view.subviews {
            if let found = firstTextView(in: subview) { return found }
        }
        return nil
    }

    /// Follows a SwiftUI size change. Growing applies at once; shrinking
    /// waits for the content's transition to finish, so the window doesn't
    /// clip chrome that is still animating to its smaller size.
    func followContentSize(_ size: NSSize, then completion: @escaping () -> Void) {
        pendingShrink?.cancel()
        pendingShrink = nil
        guard isVisible, size.height < frame.height - 0.5 else {
            setContentSize(size)
            completion()
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.setContentSize(size)
            completion()
        }
        pendingShrink = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    override func setContentSize(_ newSize: NSSize) {
        let currentFrame = frame
        let newFrame = NSRect(
            x: currentFrame.minX,
            y: currentFrame.maxY - newSize.height,
            width: newSize.width,
            height: newSize.height
        )
        if newFrame == currentFrame { return }
        setFrame(newFrame, display: true, animate: false)
    }
}

/// The invisible window `relinquishKeyStatus` hands key status to.
private final class KeyStandIn: NSPanel {
    override var canBecomeKey: Bool { true }
}
