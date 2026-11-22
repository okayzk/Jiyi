import Foundation

/// Dictionary lookup state carried alongside the provider segments. A
/// failure removes the segment rather than surfacing an error row: the
/// dictionary is an optional enhancement, not a translation provider.
struct DictionarySegment: Equatable {
    var state: DictionaryState
    /// The source picked from the card's switch menu; nil for the automatic
    /// lookup through the sources in order.
    var requestedSource: DictionarySource? = nil
}
