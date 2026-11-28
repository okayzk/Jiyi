// Modified by Targo contributors.
import Foundation

/// Single emission of a `TranslationProvider.translate(...)` stream.
///
/// - `output` is a snapshot of what's known so far. For non-streaming
///   providers there is exactly one emission with `isFinal == true`. For
///   streaming (AI) providers each delta carries the cumulative parsed
///   output; only the last emission has `isFinal == true`.
/// - `raw` carries the underlying text accumulated so far (mostly useful for
///   AI parsing). Empty for non-streaming providers.
struct TranslationProviderEmission: Equatable {
    var output: TranslationOutput
    var raw: String
    var isFinal: Bool
}
