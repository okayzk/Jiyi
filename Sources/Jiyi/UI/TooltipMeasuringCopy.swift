import SwiftUI

private struct TooltipMeasuringCopyKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside the invisible copy of the tooltip that only measures the
    /// expanded size. Views skip their animations there: nobody sees them,
    /// and they would cost CPU for nothing.
    var isTooltipMeasuringCopy: Bool {
        get { self[TooltipMeasuringCopyKey.self] }
        set { self[TooltipMeasuringCopyKey.self] = newValue }
    }
}
