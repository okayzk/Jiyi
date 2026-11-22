import SwiftUI

/// One settings pane: a column of groups that takes its natural height and
/// only scrolls once it would be taller than `SettingsStyle.maxPaneHeight`.
/// The measured height becomes the hosting controller's preferred size, which
/// the tab controller turns into the window height.
struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsStyle.groupSpacing) {
                content()
            }
            .padding(SettingsStyle.pagePadding)
            .frame(width: SettingsStyle.paneWidth, alignment: .leading)
            .readHeight { contentHeight = $0 }
        }
        .scrollIndicators(contentHeight > SettingsStyle.maxPaneHeight ? .automatic : .never)
        .frame(
            width: SettingsStyle.paneWidth,
            height: min(max(contentHeight, 1), SettingsStyle.maxPaneHeight)
        )
    }
}
