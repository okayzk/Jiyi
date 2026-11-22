import Foundation

/// AI-only extras: the phonetic and the smart explanation.
struct ResultRowAIOptions {
    var phoneticEnabled: Bool
    var explanationEnabled: Bool
    var explanationExpanded: Bool
    var toggleExplanation: () -> Void
    var sourceText: String
}
