// Modified by Targo contributors.
import Foundation

extension AppDelegate {
    func translateSelection() {
        AppLogger.log("translateSelection invoked")
        currentTranslationTask?.cancel()
        currentScreenshotTask?.cancel()
        // Lazy permission check: the user just expressed intent to use a
        // feature, this is the right moment to ensure its prerequisites.
        // Accessibility is needed because SelectedTextProvider's pasteboard
        // fallback simulates ⌘C. (Input Monitoring isn't checked here —
        // if this code is running via the hotkey, IM must already be
        // granted, otherwise the keyDown wouldn't have reached us.)
        guard PermissionChecker.isAccessibilityTrusted else {
            AppLogger.log("translateSelection: accessibility not granted, surfacing error")
            viewModel.showError(AppError.accessibilityPermissionRequired)
            panelController.show(anchor: .mouse)
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                AppLogger.log("translateSelection: reading current selection")
                let selection = try await self.viewModel.readCurrentSelection()
                try Task.checkCancellation()
                AppLogger.log("translateSelection: got selection length=\(selection.text.count)")
                TranslationStats.shared.recordTranslation()
                self.viewModel.beginTextTranslation(source: selection.text)
                self.panelController.show(anchor: selection.anchorRect.map { .rect($0) } ?? .mouse, activate: false)
                AppLogger.log("translateSelection: panel shown, requesting translation")
                await self.viewModel.translateSelection(selection)
                try Task.checkCancellation()
                AppLogger.log("translateSelection: translation finished")
            } catch is CancellationError {
                AppLogger.log("translateSelection: cancelled by newer request")
            } catch {
                AppLogger.log("translateSelection: error \(error)")
                if case AppError.noSelectedText = error {
                    // Nothing selected — offer the manual editor instead
                    // of a dead-end error.
                    self.panelController.showInput(anchor: .mouse)
                    return
                }
                self.viewModel.showError(error)
                self.panelController.show(anchor: .mouse)
            }
        }
        currentTranslationTask = task
    }

    /// Translate text we already hold — the header refresh (bypassing the
    /// cache), the manual-entry editor, and external URL-scheme callers.
    /// The first two already have the panel on screen; `showPanel` covers
    /// the third by anchoring a fresh tooltip at the mouse. `preservesLineBreaks`
    /// defaults to the current state's flag, so a refresh treats the text the
    /// way the first translation did.
    func translateText(
        _ text: String,
        bypassCache: Bool,
        showPanel: Bool = false,
        preservesLineBreaks: Bool? = nil
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let keepsLines = preservesLineBreaks ?? viewModel.state.preservesLineBreaks
        AppLogger.log("translateText invoked length=\(trimmed.count) bypassCache=\(bypassCache) showPanel=\(showPanel) keepsLines=\(keepsLines)")
        currentTranslationTask?.cancel()
        currentScreenshotTask?.cancel()
        let task = Task { [weak self] in
            guard let self else { return }
            TranslationStats.shared.recordTranslation()
            let selection = SelectedText(text: trimmed, anchorRect: nil)
            self.viewModel.beginTextTranslation(source: trimmed, preservesLineBreaks: keepsLines)
            if showPanel {
                // External entry points (e.g. the PopClip extension) have no
                // tooltip on screen yet; anchor it at the mouse, which is
                // still next to the selection PopClip was showing over.
                self.panelController.show(anchor: .mouse, activate: false)
            }
            await self.viewModel.translateSelection(
                selection,
                bypassCache: bypassCache,
                preservesLineBreaks: keepsLines
            )
        }
        currentTranslationTask = task
    }
}
