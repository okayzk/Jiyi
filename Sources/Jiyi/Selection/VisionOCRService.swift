// Modified by Targo contributors.
import Foundation

/// On-device text recognition for screenshot translation, run by a helper process
/// (`TextRecognizer`) that exits after each reading, so the app keeps none of Vision's
/// memory. A reading takes about 0.3 s including the helper's start.
@MainActor
enum VisionOCRService {
    /// Default recognition languages (BCP-47), tuned for the typical Targo
    /// user: simplified Chinese, English, Japanese. Users can extend the
    /// list from settings. Order matters — Vision prefers earlier entries
    /// when text is ambiguous.
    static let defaultLanguages: [String] = ["zh-Hans", "en-US", "ja-JP"]

    private static var warmUp: Process?
    private static var warmedLanguages: [String]?

    /// The text in the image file, soft-wrapped lines merged into paragraphs; empty when
    /// Vision found none. Cancelling the task stops the helper.
    static func recognize(imageAt url: URL, languages: [String]) async throws -> String {
        let languages = languages.isEmpty ? defaultLanguages : languages
        // A reader started beside a running warm-up compiles the models again and
        // finishes after it (Kamira measured 52 s against 42 s).
        if let warmUp, warmUp.isRunning {
            AppLogger.log("vision ocr waiting for warm-up")
            await waitForExit(warmUp)
        }
        try Task.checkCancellation()

        let started = Date()
        let helper = Process()
        let output = Pipe()
        helper.executableURL = Bundle.main.executableURL
        helper.arguments = [TextRecognizer.readArgument, url.path, languages.joined(separator: ",")]
        helper.standardOutput = output
        helper.standardError = FileHandle.nullDevice
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                do {
                    try helper.run()
                } catch {
                    AppLogger.log("vision ocr helper failed to start: \(error.localizedDescription)")
                    continuation.resume(throwing: error)
                    return
                }
                // Read while the helper runs: a long text would otherwise fill the pipe
                // and stall it.
                DispatchQueue.global(qos: .userInitiated).async {
                    let data = output.fileHandleForReading.readDataToEndOfFile()
                    helper.waitUntilExit()
                    let ms = Int(Date().timeIntervalSince(started) * 1000)
                    guard helper.terminationStatus == 0 else {
                        AppLogger.log("vision ocr failed status=\(helper.terminationStatus) latencyMs=\(ms)")
                        continuation.resume(throwing: AppError.noScreenshotText)
                        return
                    }
                    let text = String(decoding: data, as: UTF8.self)
                    AppLogger.log("vision ocr ok latencyMs=\(ms) chars=\(text.count) langs=\(languages.joined(separator: ","))")
                    continuation.resume(returning: text)
                }
            }
        } onCancel: {
            // `terminate()` raises on a helper that hasn't started.
            if helper.isRunning { helper.terminate() }
        }
    }

    /// Has the system compile the recogniser's models for these languages, in a helper
    /// that exits, so the first reading doesn't wait for it: 30 to 50 s on a new Mac,
    /// after a macOS update or a change of signature; a quarter of a second when the
    /// system's copy on disk is current. Once per language list per run.
    static func prewarm(languages: [String]) {
        let languages = languages.isEmpty ? defaultLanguages : languages
        guard languages != warmedLanguages else { return }
        let started = Date()
        let helper = Process()
        helper.executableURL = Bundle.main.executableURL
        helper.arguments = [TextRecognizer.warmUpArgument, languages.joined(separator: ",")]
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        helper.terminationHandler = { process in
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            AppLogger.log("vision ocr warmed status=\(process.terminationStatus) latencyMs=\(ms)")
        }
        do {
            try helper.run()
        } catch {
            AppLogger.log("vision ocr warm-up failed to start: \(error.localizedDescription)")
            return
        }
        warmUp = helper
        warmedLanguages = languages
    }

    private static func waitForExit(_ process: Process) async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                process.waitUntilExit()
                continuation.resume()
            }
        }
    }
}
