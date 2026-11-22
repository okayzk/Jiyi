import AppKit
import Combine
import SwiftUI

/// A pinned note: a full translation session, not a frozen snapshot. It owns
/// a detached `TranslatorViewModel`, so the shared `TranslationResultView`
/// gives it the same switch, source editing, refresh and copy controls as the
/// live tooltip.
///
/// A note takes over the live tooltip's window instead of opening a new one:
/// the glass, the scroll position and the view state carry over, so pinning
/// doesn't flicker. Unpinning hands the window back the same way.
@MainActor
final class PinnedNoteController {
    let session: TranslatorViewModel
    let panel: TooltipPanel
    let host: NSHostingController<TranslationResultView>
    let layout: TooltipLayout

    var onUserClose: (() -> Void)?
    var onUnpin: (() -> Void)?

    private let onOpenSettings: () -> Void
    private var lastAppliedContentSize: NSSize?
    private var stateObserver: AnyCancellable?
    private var moveObserver: NSObjectProtocol?

    var topLeft: NSPoint {
        NSPoint(x: panel.frame.minX, y: panel.frame.maxY)
    }

    init(
        session: TranslatorViewModel,
        panel: TooltipPanel,
        host: NSHostingController<TranslationResultView>,
        layout: TooltipLayout,
        followsAcrossSpaces: Bool,
        onOpenSettings: @escaping () -> Void
    ) {
        self.session = session
        self.panel = panel
        self.host = host
        self.layout = layout
        self.onOpenSettings = onOpenSettings
        lastAppliedContentSize = panel.contentLayoutRect.size

        panel.title = "\(Branding.appName) note"
        panel.setAccessibilityIdentifier("tooltip.note.window")
        panel.level = .floating
        panel.collectionBehavior = Self.collectionBehavior(followsAcrossSpaces: followsAcrossSpaces)
        host.rootView = makeRootView()

        stateObserver = session.$state.sink { [weak self] state in
            guard let self else { return }
            if case .input = state {
                self.panel.allowsKeyStatus = true
                self.panel.makeKeyAndOrderFront(nil)
                self.panel.focusEditor()
            } else if self.panel.allowsKeyStatus {
                self.panel.allowsKeyStatus = false
                if self.panel.isKeyWindow {
                    // Re-ordering is how a non-activating panel gives key back.
                    self.panel.orderOut(nil)
                    self.panel.orderFrontRegardless()
                }
            }
        }
        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.updateMaxContentHeight() }
        }
    }

    private func makeRootView() -> TranslationResultView {
        TranslationResultView(
            viewModel: session,
            layout: layout,
            onClose: { [weak self] in self?.close() },
            onContentSizeChange: { [weak self] size in self?.resize(to: size) },
            onRefresh: { [weak self] source in
                self?.session.translateText(source, bypassCache: true)
            },
            onOpenSettings: onOpenSettings,
            onSubmitInput: { [weak self] text in
                self?.session.translateText(text, bypassCache: false, preservesLineBreaks: true)
            },
            onEditSource: { [weak self] source, previous in
                self?.session.showInput(prefill: source, previous: previous)
            },
            isPinnedNote: true,
            onUnpin: { [weak self] in self?.onUnpin?() },
            onSurfaceChange: { [weak self] in
                DispatchQueue.main.async { self?.panel.invalidateShadow() }
            }
        )
    }

    func owns(_ window: NSWindow?) -> Bool { window === panel }

    /// Closed by its own Close button: stop its work and drop the window.
    func close() {
        stopObserving()
        session.cancelActiveTranslations()
        TooltipSpeaker.stopAll()
        panel.orderOut(nil)
        onUserClose?()
    }

    /// Unpinning: stop observing so the live controller can take the window
    /// back. The session's work is stopped by `adoptState`.
    func relinquishWindow() {
        stopObserving()
    }

    /// Re-applies the Spaces behaviour when the setting changes, so live
    /// notes follow without being pinned again.
    func setFollowsAcrossSpaces(_ enabled: Bool) {
        panel.collectionBehavior = Self.collectionBehavior(followsAcrossSpaces: enabled)
    }

    private func stopObserving() {
        stateObserver?.cancel()
        stateObserver = nil
        if let moveObserver {
            NotificationCenter.default.removeObserver(moveObserver)
            self.moveObserver = nil
        }
    }

    private func resize(to size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        if let last = lastAppliedContentSize,
           abs(last.width - size.width) < 0.25,
           abs(last.height - size.height) < 0.25 {
            return
        }
        lastAppliedContentSize = size
        panel.followContentSize(size) { [weak self] in
            self?.updateMaxContentHeight()
        }
    }

    private func updateMaxContentHeight() {
        guard let screen = panel.screen ?? NSScreen.main else { return }
        let available = max(120, panel.frame.maxY - screen.visibleFrame.minY - 8)
        if layout.maxContentHeight != available {
            layout.maxContentHeight = available
        }
    }

    /// `.fullScreenAuxiliary` keeps the note over full-screen apps.
    /// `.canJoinAllSpaces` (only when the user opts in) makes it follow across
    /// desktops; `.stationary` skips the slide in Mission Control.
    private static func collectionBehavior(followsAcrossSpaces: Bool) -> NSWindow.CollectionBehavior {
        if followsAcrossSpaces {
            return [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        }
        return [.fullScreenAuxiliary]
    }
}
