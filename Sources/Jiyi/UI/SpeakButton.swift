import SwiftUI

/// Reads a text aloud, and stops it when pressed again. While speaking the
/// speaker waves animate, so it's clear which text is being read.
struct SpeakButton: View {
    let text: String
    /// Identifies this text among the window's speak buttons.
    let id: String
    var label: String = L.pick("Read Aloud", "朗读")
    var accessibilityID = "tooltip.speak"

    @ObservedObject private var speaker = TooltipSpeaker.shared
    @Environment(\.tooltipTypography) private var typography

    private var isSpeaking: Bool { speaker.speakingID == id }

    var body: some View {
        Button {
            speaker.toggle(text, id: id)
        } label: {
            SpeakerGlyph(isSpeaking: isSpeaking, size: typography.glyphSize)
        }
        .buttonStyle(TooltipIconButtonStyle())
        .help(isSpeaking ? L.pick("Stop", "停止") : label)
        .accessibilityLabel(isSpeaking ? L.pick("Stop Reading", "停止朗读") : label)
        .accessibilityIdentifier(accessibilityID)
    }
}
