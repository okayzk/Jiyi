import SwiftUI

/// The dictionary card's source: its name, then a switch to the other
/// sources that can look this selection up (none for a read-only card).
struct DictionarySourceSwitch: View {
    let source: DictionarySource
    var targets: [DictionarySource] = []
    var onSwitch: (DictionarySource) -> Void = { _ in }

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        HStack(spacing: 2) {
            Text(source.displayName)
                .font(typography.scaledFont(11))
                .foregroundStyle(.tertiary)
            if !targets.isEmpty {
                SwitchMenuButton(
                    switchTargets: targets,
                    onSwitch: onSwitch,
                    displayName: \.displayName,
                    current: source,
                    title: L.pick("Switch dictionary", "切换词典"),
                    accessibilityID: "tooltip.dictionary.switchSource"
                )
                .padding(.trailing, -ResultIconStyle.trailingOutset)
            }
        }
    }
}
