import AVFoundation

/// Tiny `AVSpeechSynthesizer` wrapper used by tooltip footers to pronounce
/// the source text when the phonetic pill is tapped. Picks a voice whose
/// language matches the detected language of the text.
@MainActor
final class TooltipSpeaker {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String) {
        speak(text, language: nil)
    }

    /// Speak with an explicit BCP-47 language when the caller knows the
    /// accent (dictionary UK/US labels). Falls back to detected-language
    /// voice selection when no matching voice is installed.
    func speak(_ text: String, language: String?) {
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
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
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
