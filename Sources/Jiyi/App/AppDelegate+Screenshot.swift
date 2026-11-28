// Modified by Targo contributors.
import Foundation

extension AppDelegate {
    /// Screenshot translation: capture → on-device Vision OCR → the regular
    /// text translation, so the result looks like a selection's.
    func translateScreenshot() {
        AppLogger.log("translateScreenshot invoked")
        currentTranslationTask?.cancel()
        currentScreenshotTask?.cancel()
        panelController.close()
        // Lazy permission check: screencapture -i requires Screen Recording
        // on macOS 10.15+. Without it the subprocess silently produces an
        // empty file. Catch ahead of time and surface a clean prompt.
        guard PermissionChecker.isScreenRecordingTrusted else {
            AppLogger.log("translateScreenshot: screen recording not granted, surfacing error")
            viewModel.showError(AppError.screenRecordingPermissionRequired)
            panelController.show(anchor: .mouse)
            return
        }
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let capture = try await self.screenshotProvider.captureInteractiveScreenshot()
                try Task.checkCancellation()
                TranslationStats.shared.recordTranslation()
                await self.runOCRThenTranslate(capture: capture)
                try Task.checkCancellation()
            } catch is CancellationError {
                AppLogger.log("translateScreenshot: cancelled by newer request")
            } catch {
                if case AppError.screenshotCancelled = error {
                    return
                }
                self.viewModel.showError(error)
                self.panelController.show(anchor: .mouse)
            }
        }
        currentScreenshotTask = task
    }

    /// The tooltip shows "recognising…" while OCR runs, then the regular
    /// text translation once text is in hand.
    private func runOCRThenTranslate(capture: ScreenshotCapture) async {
        viewModel.beginScreenshotOCR()
        panelController.show(anchor: screenshotAnchor(for: capture))

        let text: String
        do {
            text = try await VisionOCRService.recognize(
                imageData: capture.imageData,
                languages: settingsStore.configuration.ocrLanguages
            )
        } catch {
            AppLogger.log("ocr failed: \(error)")
            if Task.isCancelled { return }
            viewModel.showError(AppError.noScreenshotText)
            return
        }

        // OCR call returned. The detached Task inside VisionOCRService
        // doesn't honour outer cancellation, so re-check here before we
        // mutate any state — a newer screenshot may already have replaced
        // ours and we don't want stale text leaking through.
        if Task.isCancelled {
            AppLogger.log("ocr completed but task cancelled, discarding result")
            return
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Require at least 2 chars so a stray punctuation pick doesn't
        // masquerade as a successful recognition.
        if trimmed.count < 2 {
            AppLogger.log("ocr returned no usable text (\(trimmed.count) chars) screenshotPath=\(capture.savedPath)")
            viewModel.showError(AppError.noScreenshotText)
            return
        }

        AppLogger.log("ocr recognized \(trimmed.count) chars, routing to text translation pipeline")
        let selection = SelectedText(text: trimmed, anchorRect: nil)
        viewModel.beginTextTranslation(source: trimmed)
        await viewModel.translateSelection(selection)
    }

    /// Prefer the reverse-engineered screenshot rect (which lets the
    /// floating panel pick a side that doesn't cover the source) and fall
    /// back to the raw mouse-release point when rect detection failed.
    private func screenshotAnchor(for capture: ScreenshotCapture) -> FloatingPanelAnchor {
        if let rect = capture.recognisedRect {
            return .rect(rect)
        }
        return .point(capture.anchorPoint)
    }
}
