// Modified by Targo contributors.
import Foundation

/// Whether the provider is "AI" (rich, configurable, model-bound) or "API"
/// (flat string, built-in, free). Drives top-level segment grouping in the
/// tooltip and settings.
enum TranslationSegmentKind: String, Codable, Equatable {
    case ai
    case api
}
