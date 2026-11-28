// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    func beginScreenshotTranslation() {
        state = .screenshotLoading(
            message: L.pick("Translating…", "翻译中…"),
            model: configuration.screenshotModel,
            source: L.pick("Screenshot translation", "截图翻译")
        )
    }

    /// Transitional state shown while we're running Vision OCR on the
    /// freshly-captured screenshot, before any provider has been touched.
    /// Reuses the `.screenshotLoading` case with a different message so
    /// the tooltip just shows a spinner + the right text; once OCR is
    /// done AppDelegate calls `beginTextTranslation(...)` and the state
    /// transitions into the regular dual-segment text UI.
    func beginScreenshotOCR() {
        state = .screenshotLoading(
            message: L.pick("Recognising text…", "识别截图文字…"),
            model: "",
            source: L.pick("Screenshot translation", "截图翻译")
        )
    }

    func translateScreenshot(_ capture: ScreenshotCapture) async {
        do {
            let raw = try await services.translateScreenshot(capture.imageData, configuration) { [weak self] delta in
                self?.appendScreenshotDelta(delta)
            }
            let output = TranslationOutputParser.parse(raw)
            let trimmed = output.result.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || Self.looksLikeNoTextFallback(trimmed) {
                let preview = raw.replacingOccurrences(of: "\n", with: " ").prefix(300)
                AppLogger.log("screenshot translation flagged as no-text. rawLen=\(raw.count) parsedLen=\(trimmed.count) screenshotPath=\(capture.savedPath) rawPreview=\(preview)")
                state = .failure(DisplayError(AppError.noScreenshotText))
            } else {
                AppLogger.log("screenshot translation ok parsedLen=\(trimmed.count) screenshotPath=\(capture.savedPath)")
                // Vision-path screenshots aren't cached (each image is unique),
                // so a successful AI-vision result is always a "new" translation.
                services.recordCacheMiss()
                state = .screenshotSuccess(
                    output: output,
                    source: L.pick("Screenshot translation", "截图翻译"),
                    model: configuration.screenshotModel
                )
            }
        } catch {
            state = .failure(DisplayError(error))
        }
    }

    private func appendScreenshotDelta(_ delta: String) {
        let current: String
        if case .screenshotStreaming(let raw, _, _, _) = state {
            current = raw
        } else {
            current = ""
        }
        let updated = current + delta
        let output = TranslationOutputParser.parse(updated)
        state = .screenshotStreaming(
            raw: updated,
            output: output,
            model: configuration.screenshotModel,
            source: L.pick("Screenshot translation", "截图翻译")
        )
    }

    private static func looksLikeNoTextFallback(_ text: String) -> Bool {
        guard text.count <= 60 else { return false }
        let collapsed = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .lowercased()
        let needles = [
            "没有识别到可翻译",
            "没有可翻译",
            "未识别到",
            "未发现可翻译",
            "(notext)",
            "notranslatabletext",
            "notext"
        ]
        return needles.contains { collapsed.contains($0) }
    }
}
