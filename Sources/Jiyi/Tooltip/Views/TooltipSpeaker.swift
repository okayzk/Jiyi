// Modified by Targo contributors.
import AVFoundation
import Combine

/// Reads text aloud with a system voice matching the text's language. The
/// tooltip's speak buttons share `shared`, so only one thing speaks at a time
/// and each button can tell whether it is the one speaking (`speakingID`).
@MainActor
final class TooltipSpeaker: NSObject, ObservableObject {
    static let shared = TooltipSpeaker()

    /// The ID passed to the utterance in progress; nil when silent.
    @Published private(set) var speakingID: String?

    private let synthesizer = AVSpeechSynthesizer()
    private var currentUtterance: AVSpeechUtterance?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, id: String? = nil) {
        speak(text, language: nil, id: id)
    }

    /// Speak with an explicit BCP-47 language when the caller knows the
    /// accent (dictionary UK/US labels). Falls back to detected-language
    /// voice selection when no matching voice is installed.
    func speak(_ text: String, language: String?, id: String? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: trimmed)
        if let language, let voice = AVSpeechSynthesisVoice(language: language) {
            utterance.voice = voice
        } else {
            utterance.voice = Self.voice(for: trimmed)
        }
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        currentUtterance = utterance
        speakingID = id
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        currentUtterance = nil
        speakingID = nil
    }

    /// Posted by `stopAll()` so other players (dictionary audio) stop too.
    static let stopAllNotification = Notification.Name("\(Branding.alias)StopSpeaking")

    /// Silences every voice and audio clip the tooltip started; called when
    /// a tooltip or note closes.
    static func stopAll() {
        shared.stop()
        NotificationCenter.default.post(name: stopAllNotification, object: nil)
    }

    /// Speaks `text`, or stops if `id` is already speaking.
    func toggle(_ text: String, id: String) {
        if speakingID == id {
            stop()
        } else {
            speak(text, id: id)
        }
    }

    private func finished(_ utterance: AVSpeechUtterance) {
        guard utterance === currentUtterance else { return }
        currentUtterance = nil
        speakingID = nil
    }

    /// Detected tags look like "en" / "zh-Hans" while installed voices are
    /// region-tagged ("en-US" / "zh-CN"), so match on the primary subtag
    /// and let the system default fill in when nothing is installed.
    private static func voice(for text: String) -> AVSpeechSynthesisVoice? {
        let detected = LanguageDetector.detect(text)?.code ?? "en"
        let primary = detected.split(separator: "-").first.map(String.init) ?? detected
        let preferred: String? = switch detected {
        case "zh-Hans": "zh-CN"
        case "zh-Hant": "zh-TW"
        default: nil
        }
        if let preferred, let voice = AVSpeechSynthesisVoice(language: preferred) {
            return voice
        }
        return AVSpeechSynthesisVoice.speechVoices()
            .first { $0.language.hasPrefix(primary + "-") || $0.language == primary }
    }
}

extension TooltipSpeaker: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished(utterance) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.finished(utterance) }
    }
}
