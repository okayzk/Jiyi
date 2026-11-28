import Foundation

/// The `AIModelKind.translationOnly` path: the one-line prompt translation
/// models are trained on, and the plain text they answer with.
extension OpenAIProvider {
    /// Index-Translate's published default prompt, in one user message with
    /// no system prompt; other translation models document the same shape.
    /// Chinese targets get the Chinese wording, every other target the English.
    func translationOnlyPrompt(for text: String) -> String {
        let target = configuration.targetLanguage
        if (LanguageCode.bcp47(from: target) ?? "").hasPrefix("zh") {
            return "请将以下文本翻译为\(target)，直接输出翻译结果，不要进行任何解释：\n\n\(text)"
        }
        return "Translate the following text into \(target). Output the translation directly, without any explanation:\n\n\(text)"
    }

    /// The whole answer is the translation. A reasoning block some servers
    /// leave in (`<think>`, possibly still open while streaming) is not.
    /// Echoing the source marks it untranslatable, as the API services do.
    static func parseTranslationOnly(_ raw: String, source: String) -> TranslationOutput {
        let result = raw
            .replacingOccurrences(of: "<think>[\\s\\S]*?(?:</think>|$)", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normSource = source.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return TranslationOutput(
            result: result,
            items: result.isEmpty ? [] : [result],
            phonetic: nil,
            description: nil,
            untranslatable: !normSource.isEmpty && normSource == result.lowercased()
        )
    }
}
