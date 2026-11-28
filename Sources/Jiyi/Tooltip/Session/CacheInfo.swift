// Modified by Targo contributors.
import Foundation

/// Where a result shown from the cache came from.
struct CacheInfo: Equatable {
    let cachedAt: Date
    let source: TranslationSegmentKind
}
