// Modified by Targo contributors.
import Foundation

/// Common protocol implemented by `OpenAIProvider`, `GoogleProvider`,
/// `MicrosoftProvider`, `DeepLProvider` and `SystemTranslationProvider`.
/// Everything that translates text in Targo goes through this so the
/// ViewModel and cache layer don't have to special-case per backend.
protocol TranslationProvider: Sendable {
    /// Stable identifier — drives cache keys and UI badges.
    var id: TranslationProviderID { get }
    /// Human-readable name shown in the tooltip header (e.g. "Google",
    /// "gpt-4o", "Microsoft").
    var displayName: String { get }
    /// Optional model identifier (only AI sets this — APIs leave it nil).
    var modelHint: String? { get }

    /// Translate `text`. Implementations should:
    ///   - emit at least one final emission on success;
    ///   - propagate errors via stream termination (`throw`);
    ///   - respect Task cancellation.
    /// The target language is bound at provider construction time —
    /// each impl normalises it internally (BCP-47 for HTTP APIs, freeform
    /// prompt text for AI).
    func translate(text: String) -> AsyncThrowingStream<TranslationProviderEmission, Error>
}
