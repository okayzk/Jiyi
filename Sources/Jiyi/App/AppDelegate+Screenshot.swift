// Modified by Targo contributors.
import Foundation

extension AppDelegate {
    /// Screenshot translation has three possible flows:
    ///
    ///   1. **Vision OCR ON (default)**: capture → on-device OCR → text →
    ///      multi-provider text translation. Same UI as selection translation.
    ///   2. **Vision OCR ON + no text recognised**: auto-fall-back to AI
    ///      vision so the user still gets a translation. Requires AI to be
    ///      enabled AND `screenshotModel` configured.
    ///   3. **Vision OCR OFF**: capture → AI vision directly. Requires AI
    ///      to be enabled AND `screenshotModel` configured.
    ///
    /// When AI is disabled and OCR can't help, we surface a clear error
    /// instead of letting the underlying request fail with a generic
    /// "model not configured" message.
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
                let config = self.settingsStore.configuration
                if config.screenshotUseVisionOCR {
                    await self.runOCRThenTranslate(capture: capture)
                } else {
                    await self.runAIVisionTranslate(capture: capture)
                }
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

    /// OCR mode — try local Vision recognition first; on empty result fall
    /// back to AI vision when it's available, otherwise show a friendly
    /// "no text + no AI" error. Tooltip shows a transitional "recognising…"
    /// state while OCR runs, then switches into the regular dual-segment
    /// text translation UI once text is in hand.
    private func runOCRThenTranslate(capture: ScreenshotCapture) async {
        let config = settingsStore.configuration
        viewModel.beginScreenshotOCR()
        panelController.show(anchor: screenshotAnchor(for: capture))

        let text: String
        do {
            text = try await VisionOCRService.recognize(
                imageData: capture.imageData,
                languages: config.ocrLanguages
            )
        } catch {
            AppLogger.log("ocr failed, attempting AI vision fallback: \(error)")
            // OCR threw (e.g. Vision framework error) — try AI vision if
            // configured, otherwise tell the user why nothing happened.
            if Task.isCancelled { return }
            if isAIVisionAvailable(config: config) {
                await runAIVisionTranslate(capture: capture, alreadyShowing: true)
            } else {
                viewModel.showError(AppError.noScreenshotText)
            }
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
            AppLogger.log("ocr returned no usable text (\(trimmed.count) chars)")
            if isAIVisionAvailable(config: config) {
                AppLogger.log("falling back to AI vision")
                await runAIVisionTranslate(capture: capture, alreadyShowing: true)
            } else {
                AppLogger.log("AI vision unavailable, surfacing no-text error")
                viewModel.showError(AppError.noScreenshotText)
            }
            return
        }

        AppLogger.log("ocr recognized \(trimmed.count) chars, routing to text translation pipeline")
        let selection = SelectedText(text: trimmed, anchorRect: nil)
        viewModel.beginTextTranslation(source: trimmed)
        await viewModel.translateSelection(selection)
    }

    /// AI vision path — only run when AI is enabled AND a screenshot
    /// model is configured. The check is duplicated from
    /// `isAIVisionAvailable` so the error message can be specific (and so
    /// we don't make the user squint at a generic 'model not configured'
    /// trace when the real intent was "AI is off").
    private func runAIVisionTranslate(capture: ScreenshotCapture, alreadyShowing: Bool = false) async {
        let config = settingsStore.configuration
        guard isAIVisionAvailable(config: config) else {
            AppLogger.log("AI vision unavailable (aiEnabled=\(config.aiEnabled), model='\(config.screenshotModel)')")
            if !alreadyShowing {
                panelController.show(anchor: screenshotAnchor(for: capture))
            }
            viewModel.showError(config.aiEnabled
                ? AppError.noScreenshotModelConfigured
                : AppError.aiDisabledForVision)
            return
        }
        viewModel.beginScreenshotTranslation()
        if !alreadyShowing {
            panelController.show(anchor: screenshotAnchor(for: capture))
        }
        await viewModel.translateScreenshot(capture)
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

    private func isAIVisionAvailable(config: AppConfiguration) -> Bool {
        guard config.aiEnabled else { return false }
        let model = config.screenshotModel.trimmingCharacters(in: .whitespacesAndNewlines)
        return !model.isEmpty
    }
}
