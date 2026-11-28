// Modified by Targo contributors.
import SwiftUI

/// The results after the main one: one compact row each, service names in a
/// shared column so the texts start at the same edge. A fold line above them
/// hides and shows them; "Fold Other Results by Default" only decides how
/// each translation starts.
struct SecondaryResultList: View {
    let segments: [ProviderSegment]
    /// Read-only lists (the result under the editor) have no fold line.
    let canFold: Bool
    @Binding var expanded: Bool
    let title: (ProviderSegment) -> String
    let controls: (ProviderSegment) -> ResultRowControls?
    let aiOptions: (ProviderSegment) -> ResultRowAIOptions?
    var isSnapshot = false

    @Environment(\.tooltipTypography) private var typography
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var labelWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: typography.scaled(9)) {
            if canFold {
                foldButton
            }
            if !canFold || expanded {
                // Keyed by place: a switched service takes over its row in
                // place (see `TextSegments.displayOrder`), so the row stays
                // the same view and its switch button can turn.
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    ResultRow(
                        segment: segment,
                        title: title(segment),
                        prominence: .secondary,
                        controls: controls(segment),
                        aiOptions: aiOptions(segment),
                        labelWidth: labelWidth > 0 ? min(labelWidth, typography.scaled(110)) : nil,
                        isSnapshot: isSnapshot
                    )
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                }
            }
        }
        // Widest service name, measured from hidden unconstrained copies.
        .background {
            VStack(alignment: .leading) {
                ForEach(segments) { segment in
                    Text(title(segment))
                        .font(typography.label)
                        .fixedSize()
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: LabelWidthKey.self, value: proxy.size.width)
                        })
                }
            }
            .hidden()
            .accessibilityHidden(true)
        }
        .onPreferenceChange(LabelWidthKey.self) { labelWidth = $0 }
    }

    private var foldButton: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86)) {
                expanded.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                Text(expanded
                     ? L.pick("Hide other results", "收起其他结果")
                     : L.pick("\(segments.count) more results", "另有 \(segments.count) 个结果"))
                Image(systemName: "chevron.right")
                    .font(.system(size: typography.iconSize - 1, weight: .semibold))
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .font(typography.label)
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(expanded ? L.pick("Expanded", "已展开") : L.pick("Collapsed", "已收起"))
        .accessibilityIdentifier("tooltip.otherResults")
    }

    private struct LabelWidthKey: PreferenceKey {
        static var defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
}
