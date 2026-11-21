import AVFoundation
import Combine
import Foundation

/// Pronunciation player for the dictionary card.
///
/// Youdao entries carry UK/US MP3 URLs, which sound natural and match the
/// displayed IPA. The macOS dictionary fallback has no audio URL, so it
/// speaks the headword with a system voice matching the accent
/// (`en-GB` / `en-US`). Playback is best-effort: a network/audio failure is
/// silent and never affects the dictionary card.
@MainActor
final class DictionarySpeaker: ObservableObject {
    /// The accent whose recording is playing; nil when silent. A system
    /// voice fallback reports through `TooltipSpeaker.shared` instead.
    @Published private(set) var playingAccent: String?

    private var player: AVPlayer?
    private let speech = TooltipSpeaker.shared
    private var stopObserver: NSObjectProtocol?
    private var endObserver: NSObjectProtocol?

    init() {
        stopObserver = NotificationCenter.default.addObserver(
            forName: TooltipSpeaker.stopAllNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
    }

    deinit {
        if let stopObserver {
            NotificationCenter.default.removeObserver(stopObserver)
        }
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    /// The `TooltipSpeaker` id of the system-voice fallback for an accent.
    static func speechID(accent: String?, text: String) -> String {
        "dictionary|\(accent ?? "")|\(text)"
    }

    /// Plays, or stops when this accent is already playing.
    func toggle(_ phonetic: DictionaryEntry.Phonetic?, text: String) {
        let accent = phonetic?.accent
        if playingAccent == accent && player != nil
            || speech.speakingID == Self.speechID(accent: accent, text: text) {
            stop()
        } else {
            play(phonetic, text: text)
        }
    }

    func play(_ phonetic: DictionaryEntry.Phonetic?, text: String) {
        stopPlayer()

        if let phonetic,
           let raw = phonetic.audioURL,
           let url = URL(string: raw) {
            speech.stop()
            let item = AVPlayerItem(url: url)
            let player = AVPlayer(playerItem: item)
            self.player = player
            playingAccent = phonetic.accent
            endObserver = NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: item,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.stopPlayer() }
            }
            player.play()
            return
        }

        let language: String?
        switch phonetic?.accent {
        case "UK":
            language = "en-GB"
        case "US":
            language = "en-US"
        default:
            language = nil
        }
        speech.speak(text, language: language, id: Self.speechID(accent: phonetic?.accent, text: text))
    }

    /// Silences this card's recording and its system-voice fallback, never
    /// another control's speech.
    func stop() {
        stopPlayer()
        if speech.speakingID?.hasPrefix("dictionary|") == true {
            speech.stop()
        }
    }

    private func stopPlayer() {
        player?.pause()
        player = nil
        playingAccent = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
    }
}
