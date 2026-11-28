// Modified by Targo contributors.
import Foundation

/// A translation found in the cache, as a session shows it.
struct CachedTranslation: Equatable {
    let output: TranslationOutput
    let createdAt: Date
    let source: TranslationSegmentKind
}
