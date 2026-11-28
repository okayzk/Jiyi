// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    /// Shown while Vision OCR reads the fresh screenshot, before any service
    /// runs; AppDelegate then starts the regular text translation.
    func beginScreenshotOCR() {
        state = .recognizingScreenshot
    }
}
