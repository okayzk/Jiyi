import SwiftUI

/// The speaker shown by every read-aloud control (results, the original,
/// AI phonetics, dictionary pronunciations): an outline while idle, filled
/// in the accent colour with moving waves while speaking. It swaps without
/// a cross-fade, which would flash a filled speaker in the idle colour.
struct SpeakerGlyph: View {
    let isSpeaking: Bool
    let size: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let name = isSpeaking ? "speaker.wave.2.fill" : "speaker.wave.2"
        Image(systemName: name)
            .font(.system(size: size * ResultIconStyle.opticalScale(for: name), weight: ResultIconStyle.weight))
            .foregroundStyle(isSpeaking ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.foreground))
            .symbolEffect(.variableColor.iterative, isActive: isSpeaking && !reduceMotion)
    }
}
