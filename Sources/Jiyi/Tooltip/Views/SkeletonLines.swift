import SwiftUI

/// Placeholder bars where text is about to appear, as tall in total as the
/// lines of text they stand in for, breathing softly while they wait. Taking
/// the text's room up front keeps the window from jumping when it lands.
///
/// All bars pulse together, so one line and several look alike (a sweeping
/// highlight sized to the row looked bright and heavy on a single short bar).
/// The pulse runs only while a visible placeholder is on screen.
struct SkeletonLines: View {
    /// Fraction of the available width each bar takes.
    let widths: [CGFloat]
    /// Line height of the text the bars stand in for.
    let lineHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isTooltipMeasuringCopy) private var isMeasuringCopy
    @State private var dimmed = false

    private var animates: Bool { !reduceMotion && !isMeasuringCopy }

    /// Bar, gap and outer padding are each half a line, so `n` bars take
    /// exactly `n` lines.
    private static let barRatio: CGFloat = 0.5

    /// Height of `lines` bars for text of `lineHeight`, so a row can keep
    /// the placeholder's room while its text streams in.
    static func height(lines: Int, lineHeight: CGFloat) -> CGFloat {
        CGFloat(max(1, lines)) * lineHeight
    }

    var body: some View {
        VStack(alignment: .leading, spacing: lineHeight * Self.barRatio) {
            ForEach(Array(widths.enumerated()), id: \.offset) { _, fraction in
                GeometryReader { proxy in
                    Capsule()
                        .fill(Color.primary.opacity(0.07))
                        .frame(width: proxy.size.width * fraction)
                }
                .frame(height: lineHeight * Self.barRatio)
            }
        }
        .padding(.vertical, lineHeight * Self.barRatio / 2)
        .opacity(dimmed ? 0.45 : 1)
        .onAppear {
            guard animates else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                dimmed = true
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L.pick("Translating", "正在翻译"))
    }
}
