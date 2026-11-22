import SwiftUI

extension View {
    /// Stable identifier for scripts and assistive apps; nil leaves the view
    /// untouched instead of giving it an empty identifier.
    @ViewBuilder
    func accessibilityID(_ id: String?) -> some View {
        if let id {
            accessibilityIdentifier(id)
        } else {
            self
        }
    }
}
