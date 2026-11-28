import Foundation

/// What kind of model the AI service's translation model is. A general LLM
/// follows the tagged output protocol (senses, phonetic, explanation); a
/// translation-only model gets the one-line prompt such models are trained
/// on and returns plain text.
enum AIModelKind: String, Codable, CaseIterable, Equatable {
    case general
    case translationOnly
}
