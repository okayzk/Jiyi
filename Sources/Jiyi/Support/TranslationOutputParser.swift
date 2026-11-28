// Modified by Targo contributors.
import Foundation

enum TranslationOutputParser {
    /// Parse a possibly-incomplete model response. During streaming the closing
    /// tag may not have arrived yet — in that case we fall back to "everything
    /// after the opening `<jiyi-result>`" as the in-progress result so the user
    /// sees text appearing token by token.
    ///
    /// The protocol puts the metadata tags (phonetic, desc, translatable)
    /// beside `<jiyi-result>`, so they are read only from outside it. Some
    /// models nest them inside the result; those copies are dropped from the
    /// text and ignored, since a model that misplaces the tag also tends to
    /// misjudge it (a translated sentence flagged untranslatable).
    static func parse(_ raw: String) -> TranslationOutput {
        let outside = removingResultBlock(from: raw)
        let phonetic = extractClosedTag("\(Branding.namespace)-phonetic", from: outside)
        let description = extractClosedTag("\(Branding.namespace)-desc", from: outside)
        // `<jiyi-translatable>` is optional. We only recognise the literal
        // string `false` (case-insensitive). Anything else — absent, `true`,
        // empty, weird — is treated as translatable. Prompt teaches the
        // model to emit exactly `false` so we stay strict on input.
        let translatableTag = (extractClosedTag("\(Branding.namespace)-translatable", from: outside) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let untranslatable = translatableTag == "false"
        if let closed = extractClosedTag("\(Branding.namespace)-result", from: raw) {
            let items = extractItems(in: removingMetadata(from: closed))
            return TranslationOutput(
                result: items.joined(separator: "\n"),
                items: items,
                phonetic: phonetic,
                description: description,
                untranslatable: untranslatable
            )
        }
        if let partial = extractAfterOpenTag("\(Branding.namespace)-result", in: raw) {
            let items = extractItems(in: removingMetadata(from: partial))
            return TranslationOutput(
                result: items.joined(separator: "\n"),
                items: items,
                phonetic: phonetic,
                description: description,
                untranslatable: untranslatable
            )
        }
        // Model didn't emit any tag yet (or doesn't follow the protocol) —
        // fall back to whatever it's saying so the user isn't staring at a
        // blank panel. A response that is only the start of our own tags
        // ("<jiyi-res", or `<jiyi-translatable>` arriving first) is not text
        // yet: showing it flashed raw markup before every AI result. Complete
        // metadata tags are not text either, so what follows them still shows.
        var trimmed = removingMetadata(from: raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("<\(Branding.namespace)") || "<\(Branding.namespace)-result>".hasPrefix(trimmed) {
            trimmed = ""
        }
        return TranslationOutput(
            result: trimmed,
            items: trimmed.isEmpty ? [] : [trimmed],
            phonetic: phonetic,
            description: description,
            untranslatable: untranslatable
        )
    }

    /// Pull `<jiyi-item>...</jiyi-item>` blocks from a chunk. If we encounter
    /// any `<jiyi-item>` tag at all we treat the body as "tagged output" — even
    /// if every item turned out to be empty — and return an empty list so
    /// callers can surface a proper "no result" error instead of rendering
    /// the raw XML scaffolding to the user.
    private static func extractItems(in body: String) -> [String] {
        var items: [String] = []
        var sawAnyTag = false
        var cursor = body.startIndex
        while let openRange = body.range(of: "<\(Branding.namespace)-item>", range: cursor..<body.endIndex) {
            sawAnyTag = true
            let after = openRange.upperBound
            if let closeRange = body.range(of: "</\(Branding.namespace)-item>", range: after..<body.endIndex) {
                let inner = body[after..<closeRange.lowerBound]
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !inner.isEmpty {
                    items.append(inner)
                }
                cursor = closeRange.upperBound
            } else {
                // Partial item still streaming — surface what's there so the
                // user sees text appearing token-by-token.
                let inner = body[after...].trimmingCharacters(in: .whitespacesAndNewlines)
                if !inner.isEmpty {
                    items.append(inner)
                }
                break
            }
        }
        if !items.isEmpty { return items }
        if sawAnyTag {
            // Tags arrived but all empty — caller should treat as "no result".
            return []
        }
        // No tags at all (model ignored protocol) — fall back to raw body.
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? [] : [trimmed]
    }

    /// Metadata tags, closed or still streaming (an open tag runs to the end).
    private static let metadataPattern: String = {
        let ns = NSRegularExpression.escapedPattern(for: Branding.namespace)
        return "<\(ns)-(phonetic|desc|translatable)>[\\s\\S]*?(?:</\(ns)-\\1>|$)"
    }()

    private static func removingMetadata(from text: String) -> String {
        text.replacingOccurrences(of: metadataPattern, with: "", options: .regularExpression)
    }

    /// The response without its `<jiyi-result>` block; an unclosed block runs
    /// to the end.
    private static func removingResultBlock(from raw: String) -> String {
        guard let open = raw.range(of: "<\(Branding.namespace)-result>") else { return raw }
        let before = raw[..<open.lowerBound]
        guard let close = raw.range(of: "</\(Branding.namespace)-result>", range: open.upperBound..<raw.endIndex) else {
            return String(before)
        }
        return String(before + raw[close.upperBound...])
    }

    private static func extractClosedTag(_ tag: String, from raw: String) -> String? {
        let open = "<\(tag)>"
        let close = "</\(tag)>"
        guard let openRange = raw.range(of: open),
              let closeRange = raw.range(of: close, range: openRange.upperBound..<raw.endIndex) else {
            return nil
        }
        let inner = raw[openRange.upperBound..<closeRange.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return inner.isEmpty ? nil : inner
    }

    private static func extractAfterOpenTag(_ tag: String, in raw: String) -> String? {
        let open = "<\(tag)>"
        guard let openRange = raw.range(of: open) else { return nil }
        let trailing = raw[openRange.upperBound...]
        // Strip any partial trailing `<` so we don't show "<a" mid-token.
        var text = String(trailing)
        if let cut = text.range(of: "<", options: .backwards) {
            // Heuristic: only cut if the `<` has no matching `>` after it yet —
            // means it's the start of the closing tag we haven't finished.
            let after = text[cut.upperBound...]
            if !after.contains(">") {
                text = String(text[..<cut.lowerBound])
            }
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
