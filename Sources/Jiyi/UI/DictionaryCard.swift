import SwiftUI

/// The dictionary card above the translations. It behaves like a result
/// row: switching the source keeps the card in place, the arrows turn at
/// once, and only the entry below the headline changes, to a placeholder
/// while the new source looks up, then to its entry or a line saying it has
/// none.
struct DictionaryCard: View {
    enum Content: Equatable {
        case loading
        case entry(DictionaryEntry)
        case notFound
    }

    let headword: String
    let source: DictionarySource
    let content: Content
    /// Other sources the card can switch to; empty for a read-only card.
    var switchTargets: [DictionarySource] = []
    var onSwitch: (DictionarySource) -> Void = { _ in }

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(headword)
                    .font(typography.scaledFont(21, weight: .semibold))
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                Spacer(minLength: 8)
                DictionarySourceSwitch(source: source, targets: switchTargets, onSwitch: onSwitch)
            }
            switch content {
            case .loading:
                SkeletonLines(widths: [0.45, 0.9, 0.6], lineHeight: (typography.base + 3) * 1.25)
                    .accessibilityLabel(L.pick("Looking up", "正在查词"))
            case .entry(let entry):
                DictionaryEntryBody(entry: entry)
                    .transition(.opacity)
            case .notFound:
                Text(L.pick("No entry in \(source.displayName)", "\(source.displayName)里没有这个词"))
                    .font(typography.detail)
                    .foregroundStyle(.secondary)
                    .transition(.opacity)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tooltip.dictionary")
    }
}
