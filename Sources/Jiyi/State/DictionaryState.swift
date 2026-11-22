import Foundation

enum DictionaryState: Equatable {
    case loading
    case success(DictionaryEntry)
    /// Only after a switch: the picked source has no entry.
    case notFound(DictionarySource)
}
