// Modified by Targo contributors.
import Foundation

enum TooltipMarkdown {
    /// Inline-only parse that always returns *something*. Block elements
    /// (headings, code fences) get collapsed to plain text — that's fine
    /// because our `<jiyi-desc>` is conventional inline-style content.
    static func render(_ source: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        if let attr = try? AttributedString(markdown: source, options: options) {
            return attr
        }
        return AttributedString(source)
    }
}
