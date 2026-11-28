// Modified by Targo contributors.
import SwiftUI

/// Smoothly animates an inline section from height `0` to its measured
/// natural height (and back) by always keeping a hidden measurement copy in
/// the layout. The visible copy fades while the container's height
/// interpolates between the two endpoints — SwiftUI owns the whole
/// animation, AppKit only follows the SwiftUI fitting size frame-by-frame.
struct CollapsibleSection<Content: View>: View {
    let isExpanded: Bool
    let animation: Animation
    @ViewBuilder var content: () -> Content

    @State private var measuredHeight: CGFloat = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            content()
                .fixedSize(horizontal: false, vertical: true)
                .readHeight { measuredHeight = $0 }
                .opacity(0)
                .allowsHitTesting(false)

            content()
                .fixedSize(horizontal: false, vertical: true)
                .opacity(isExpanded ? 1 : 0)
        }
        .frame(height: isExpanded ? measuredHeight : 0, alignment: .top)
        .clipped()
        .animation(animation, value: isExpanded)
    }
}
