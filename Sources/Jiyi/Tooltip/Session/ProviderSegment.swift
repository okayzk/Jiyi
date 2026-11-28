// Modified by Targo contributors.
import Foundation

/// Per-provider segment carrying everything the UI needs to render one row.
struct ProviderSegment: Equatable, Identifiable {
    let id: TranslationProviderID
    let displayName: String
    let modelHint: String?
    var state: SegmentState
    /// Failures since this provider last succeeded (this app run). At
    /// `APISegmentsBlock.collapseAfterFailures` the row collapses.
    var consecutiveFailures: Int = 0
}
