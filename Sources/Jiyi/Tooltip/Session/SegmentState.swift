// Modified by Targo contributors.
import Foundation

/// Per-segment lifecycle state. AI hits `.streaming(...)` between `.loading`
/// and `.success`; API providers go straight from `.loading` to `.success`
/// or `.failure`.
enum SegmentState: Equatable {
    case loading
    case streaming(raw: String, output: TranslationOutput)
    case success(output: TranslationOutput, latencyMs: Int?, fromCache: Bool, cacheInfo: CacheInfo?)
    case failure(DisplayError)

    var hasContent: Bool {
        switch self {
        case .streaming(_, let output): return !output.items.isEmpty
        case .success(let output, _, _, _): return !output.items.isEmpty
        case .loading, .failure: return false
        }
    }

    /// `TranslationOutput` derived from this state for read-only display.
    var output: TranslationOutput {
        switch self {
        case .streaming(_, let output): return output
        case .success(let output, _, _, _): return output
        case .loading, .failure: return .empty
        }
    }
}
