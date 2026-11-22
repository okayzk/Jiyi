import AppKit
import Combine
import QuartzCore
import SwiftUI

/// Owns the live tooltip window and the pinned notes. The live window is
/// created on demand; pinning hands it to a note and the next translation
/// gets a fresh one, unpinning hands the note's window back.
@MainActor
final class FloatingPanelController {
    private let viewModel: TranslatorViewModel
    private let onRefresh: (String) -> Void
    private let onOpenSettings: () -> Void
    private let onSubmitInput: (String) -> Void

    /// The live window and its SwiftUI host, nil until first needed and
    /// again right after they were handed to a note.
    private var livePanel: TooltipPanel?
    private var liveHost: NSHostingController<TranslationResultView>?
    /// Caps the tooltip's scrollable height to the room left on screen.
    private var tooltipLayout = TooltipLayout()
    private var lastAppliedContentSize: NSSize?
    /// Where the tooltip was placed and what it was placed against, so a
    /// window that grows after showing can be placed again while the user
    /// hasn't moved it.
    private var placementAnchor: FloatingPanelAnchor?
    private var placedTopLeft: NSPoint?

    private var configObserver: AnyCancellable?
    private var stateObserver: AnyCancellable?
    private var spaceChangeObserver: NSObjectProtocol?
    private var outsideClickGlobalMonitor: Any?
    private var outsideClickLocalMonitor: Any?
    private var panelMoveObserver: NSObjectProtocol?

    private var noteControllers: [PinnedNoteController] = []

    init(
        viewModel: TranslatorViewModel,
        onRefresh: @escaping (String) -> Void = { _ in },
        onOpenSettings: @escaping () -> Void = {},
        onSubmitInput: @escaping (String) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.onRefresh = onRefresh
        self.onOpenSettings = onOpenSettings
        self.onSubmitInput = onSubmitInput
        spaceChangeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.close(reason: "space changed") }
        }
        // Push the "notes on all desktops" setting into every live note.
        configObserver = viewModel.$configuration
            .map(\.pinnedNoteFollowsAcrossSpaces)
            .removeDuplicates()
            .sink { [weak self] enabled in
                self?.noteControllers.forEach { $0.setFollowsAcrossSpaces(enabled) }
            }
        // Key status is only wanted while the editor is up; hand it back the
        // moment the state moves on so the result renders as a normal tooltip.
        stateObserver = viewModel.$state
            .sink { [weak self] state in
                if case .input = state { return }
                self?.relinquishKeyStatus()
            }
    }

    deinit {
        if let spaceChangeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceChangeObserver)
        }
    }

    /// The live window, created on first use.
    private var panel: TooltipPanel {
        if let livePanel { return livePanel }
        let host = NSHostingController(rootView: makeRootView())
        host.sizingOptions = []
        host.view.wantsLayer = true
        host.view.layer?.backgroundColor = NSColor.clear.cgColor
        let panel = TooltipPanel.make()
        configureAsLive(panel)
        panel.contentViewController = host
        livePanel = panel
        liveHost = host
        lastAppliedContentSize = nil
        return panel
    }

    private func configureAsLive(_ panel: TooltipPanel) {
        panel.title = Branding.appName
        panel.setAccessibilityIdentifier("tooltip.window")
        panel.level = .popUpMenu
        panel.collectionBehavior = [.fullScreenAuxiliary]
    }

    func show(anchor: FloatingPanelAnchor = .mouse, activate: Bool = true, animated: Bool = true) {
        let panel = self.panel
        ensureSized()

        let topLeft = TooltipPlacement.topLeft(for: anchor, size: panel.frame.size)
        let entering = !panel.isVisible && animated
        if entering {
            tooltipLayout.appearAnchor = TooltipPlacement.growthAnchor(
                for: anchor, topLeft: topLeft, size: panel.frame.size
            )
            panel.alphaValue = 0
        }
        panel.setFrameTopLeftPoint(topLeft)
        placementAnchor = anchor
        placedTopLeft = topLeft
        updateMaxContentHeight()

        if activate {
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            panel.orderFrontRegardless()
        }

        if entering {
            // One run-loop turn later, once SwiftUI has drawn the new state:
            // fading in at once showed the last translation for a frame.
            DispatchQueue.main.async { [weak self] in
                guard let self, let panel = self.livePanel, panel.isVisible else { return }
                self.tooltipLayout.entrance = .shown(animated: true)
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.16
                    context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    panel.animator().alphaValue = 1
                }
            }
        } else {
            panel.alphaValue = 1
            tooltipLayout.entrance = .shown(animated: false)
        }

        startDismissalMonitors()
        startPanelMoveObserver()
    }

    func close(reason: String = "closed") {
        if livePanel?.isVisible == true {
            AppLogger.log("tooltip close: \(reason)")
        }
        stopDismissalMonitors()
        stopPanelMoveObserver()
        guard let livePanel, livePanel.isVisible else { return }
        TooltipSpeaker.stopAll()
        livePanel.allowsKeyStatus = false
        livePanel.orderOut(nil)
        // Ready the next entrance while nobody sees the window.
        tooltipLayout.entrance = .hidden
    }

    /// Esc handler fed by the global hotkey tap. After ⌥D the panel is
    /// shown without becoming key, so a local key monitor would never see Esc.
    @discardableResult
    func closeIfVisible() -> Bool {
        guard let livePanel, livePanel.isVisible else { return false }
        close(reason: "escape")
        return true
    }

    /// Manual-entry mode. The panel becomes key so the editor takes
    /// keystrokes, but the app is not activated: a non-activating panel
    /// receives keys while the user's app stays frontmost.
    func showInput(anchor: FloatingPanelAnchor) {
        viewModel.showInput()
        panel.allowsKeyStatus = true
        show(anchor: anchor, activate: false)
        panel.makeKeyAndOrderFront(nil)
        panel.focusEditor()
    }

    /// Reopen the editor for a finished translation. The panel is already
    /// on screen, so this only swaps the state and takes key status.
    func editSource(_ source: String, previous: TextSegments) {
        viewModel.showInput(prefill: source, previous: previous)
        panel.allowsKeyStatus = true
        panel.makeKeyAndOrderFront(nil)
        panel.focusEditor()
    }

    /// A key window renders Liquid Glass in its clear "active" form, so the
    /// read-only tooltip must not be key. Re-ordering is the sanctioned way
    /// for a non-activating panel to give key status back.
    private func relinquishKeyStatus() {
        guard let livePanel, livePanel.allowsKeyStatus else { return }
        livePanel.allowsKeyStatus = false
        if livePanel.isKeyWindow, livePanel.isVisible {
            livePanel.orderOut(nil)
            livePanel.orderFrontRegardless()
        }
    }

    // MARK: - Pinning

    /// Turn the live window into a note in place. The note gets a detached
    /// session seeded from this one, so its controls run the same pipeline;
    /// the live controller forgets the window and builds a new one next time.
    private func pin() {
        guard let panel = livePanel, let host = liveHost, panel.isVisible,
              let session = viewModel.makeDetachedSession() else { return }

        stopDismissalMonitors()
        stopPanelMoveObserver()
        livePanel = nil
        liveHost = nil
        let layout = tooltipLayout
        tooltipLayout = TooltipLayout()

        let note = PinnedNoteController(
            session: session,
            panel: panel,
            host: host,
            layout: layout,
            followsAcrossSpaces: viewModel.configuration.pinnedNoteFollowsAcrossSpaces,
            onOpenSettings: onOpenSettings
        )
        note.onUserClose = { [weak self, weak note] in
            guard let self, let note else { return }
            self.noteControllers.removeAll { $0 === note }
        }
        note.onUnpin = { [weak self, weak note] in
            guard let self, let note else { return }
            self.unpin(note)
        }
        noteControllers.append(note)
        AppLogger.log("pin: tooltip became a note")
    }

    /// Hand a note's window back to the live tooltip: adopt the note's state
    /// (restarting unfinished providers), drop any other live window, and
    /// rebind the note's view to the live session.
    private func unpin(_ note: PinnedNoteController) {
        note.relinquishWindow()
        noteControllers.removeAll { $0 === note }
        viewModel.adoptState(from: note.session)

        if let old = livePanel, old !== note.panel {
            old.orderOut(nil)
        }
        stopDismissalMonitors()
        stopPanelMoveObserver()
        livePanel = note.panel
        liveHost = note.host
        tooltipLayout = note.layout
        lastAppliedContentSize = note.panel.contentLayoutRect.size
        // The user put the note where it is; never re-place it.
        placementAnchor = nil
        placedTopLeft = nil
        configureAsLive(note.panel)
        note.host.rootView = makeRootView()

        startDismissalMonitors()
        startPanelMoveObserver()
        if case .input = viewModel.state {
            note.panel.allowsKeyStatus = true
            note.panel.makeKeyAndOrderFront(nil)
            note.panel.focusEditor()
        }
        AppLogger.log("unpin: note became the tooltip")
    }

    // MARK: - Dismissal monitors

    private func startDismissalMonitors() {
        stopDismissalMonitors()
        outsideClickGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close(reason: "click in another app") }
        }
        outsideClickLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            if event.window === self.livePanel { return event }
            if self.noteControllers.contains(where: { $0.owns(event.window) }) { return event }
            // A result's switch menu opens in its own pop-up window; picking
            // an item there must not count as an outside click.
            if let window = event.window,
               window.level == .popUpMenu || window.className.localizedCaseInsensitiveContains("menu") {
                return event
            }
            self.close(reason: "click in another Jiyi window")
            return event
        }
    }

    private func stopDismissalMonitors() {
        [outsideClickGlobalMonitor, outsideClickLocalMonitor].forEach {
            if let monitor = $0 { NSEvent.removeMonitor(monitor) }
        }
        outsideClickGlobalMonitor = nil
        outsideClickLocalMonitor = nil
    }

    // MARK: - Panel move observer (drag → recompute max content height)

    private func startPanelMoveObserver() {
        stopPanelMoveObserver()
        guard let livePanel else { return }
        panelMoveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: livePanel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.updateMaxContentHeight() }
        }
    }

    private func stopPanelMoveObserver() {
        if let panelMoveObserver {
            NotificationCenter.default.removeObserver(panelMoveObserver)
            self.panelMoveObserver = nil
        }
    }

    // MARK: - Sizing

    private func ensureSized() {
        guard let view = liveHost?.view else { return }
        view.layoutSubtreeIfNeeded()
        resizePanel(to: view.fittingSize)
    }

    private func resizePanel(to newSize: NSSize) {
        guard newSize.width > 1, newSize.height > 1, let livePanel else { return }
        if let last = lastAppliedContentSize,
           abs(last.width - newSize.width) < 0.25,
           abs(last.height - newSize.height) < 0.25 {
            return
        }
        lastAppliedContentSize = newSize
        livePanel.followContentSize(newSize) { [weak self, weak livePanel] in
            guard let self, let livePanel else { return }
            self.replaceIfOffScreen(livePanel)
            // The panel is top-anchored, so its bottom edge may have moved.
            self.updateMaxContentHeight()
        }
    }

    /// The tooltip is placed with the size it has when it opens; content
    /// arriving later can widen it past the screen edge. Place it again
    /// (flipping to the anchor's other side) unless the user has dragged it.
    private func replaceIfOffScreen(_ panel: TooltipPanel) {
        guard let anchor = placementAnchor, let placed = placedTopLeft else { return }
        let frame = panel.frame
        guard abs(frame.minX - placed.x) < 0.5, abs(frame.maxY - placed.y) < 0.5 else {
            // Moved by the user: their position wins from now on.
            placementAnchor = nil
            return
        }
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: frame.midX, y: frame.maxY)) })
            ?? NSScreen.main
        guard let visible = screen?.visibleFrame,
              frame.maxX > visible.maxX || frame.minX < visible.minX else { return }
        let topLeft = TooltipPlacement.topLeft(for: anchor, size: frame.size)
        panel.setFrameTopLeftPoint(topLeft)
        placedTopLeft = topLeft
    }

    private func makeRootView() -> TranslationResultView {
        TranslationResultView(
            viewModel: viewModel,
            layout: tooltipLayout,
            onClose: { [weak self] in self?.close() },
            onContentSizeChange: { [weak self] size in
                self?.resizePanel(to: NSSize(width: size.width, height: size.height))
            },
            onRefresh: { [weak self] source in self?.onRefresh(source) },
            onOpenSettings: { [weak self] in
                self?.close()
                // Opened after this click finishes, not inside the tooltip's
                // own event handling.
                DispatchQueue.main.async { self?.onOpenSettings() }
            },
            onSubmitInput: { [weak self] text in self?.onSubmitInput(text) },
            onEditSource: { [weak self] source, previous in
                self?.editSource(source, previous: previous)
            },
            onPin: { [weak self] in self?.pin() },
            onSurfaceChange: { [weak self] in
                // Deferred out of the SwiftUI layout pass that reported it.
                DispatchQueue.main.async { self?.livePanel?.invalidateShadow() }
            }
        )
    }

    /// Max content height from the panel's top edge to the bottom of the
    /// visible frame (8 pt margin, 120 pt floor). Recomputed after showing,
    /// resizing and dragging; the SwiftUI scroll view follows.
    private func updateMaxContentHeight() {
        guard let livePanel else { return }
        let topY = livePanel.frame.maxY
        let probe = NSPoint(x: livePanel.frame.midX, y: topY)
        let screen = NSScreen.screens.first(where: { $0.frame.contains(probe) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let available = max(120, topY - visible.minY - 8)
        if tooltipLayout.maxContentHeight != available {
            tooltipLayout.maxContentHeight = available
        }
    }
}
