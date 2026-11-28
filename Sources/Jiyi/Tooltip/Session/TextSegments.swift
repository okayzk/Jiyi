// Modified by Targo contributors.
import Foundation

/// Snapshot of all text segments for a single translation. Stored inside
/// `TranslationState.text(...)`.
struct TextSegments: Equatable {
    var source: String
    /// API provider rows, in user-configured order. Always rendered above
    /// the AI row.
    var api: [ProviderSegment]
    /// Optional AI row (gpt-4o, claude, ollama, …).
    var ai: ProviderSegment?
    /// True iff both AI and API switches are off — UI shows an empty-state
    /// "no provider enabled" prompt with a "Open settings" CTA.
    var bothDisabled: Bool
    /// BCP-47 tag of the detected source language; nil when undecidable.
    var sourceLanguage: String? = nil
    /// Display string of the target the providers were asked for. Differs
    /// from the configured target when reverse translation kicked in.
    var targetLanguage: String = ""
    /// True when the source was typed in the editor: its line breaks are the
    /// user's own, so soft-wrap folding is skipped. Selection / PopClip / OCR
    /// sources leave this false. Every source can be edited either way.
    var preservesLineBreaks: Bool = false
    /// Optional dictionary card shown above the translation rows for eligible
    /// single words / fixed phrases. `nil` means "not a dictionary lookup";
    /// loading/success are independent of the provider segments.
    var dictionary: DictionarySegment? = nil
    /// True while a dictionary-first lookup is in flight and the normal
    /// providers have deliberately not been started yet. On a dictionary
    /// miss the view model starts the providers; on a hit the card stands
    /// alone.
    var dictionaryFirst: Bool = false
    /// Row order once services were switched or added in this translation:
    /// a replacement takes the place of the row it replaced, additions go
    /// last. Empty until then, which means "in service order".
    var displayOrder: [TranslationProviderID] = []

    /// "English → 简体中文" for the tooltip header; nil when nothing is known.
    var languagePairLabel: String? {
        guard !targetLanguage.isEmpty else { return nil }
        guard let sourceLanguage else { return targetLanguage }
        return "\(LanguageDetector.displayName(for: sourceLanguage)) → \(targetLanguage)"
    }

    var hasAnyContent: Bool {
        if let dictionary, case .success = dictionary.state { return true }
        if let ai = ai, ai.state.hasContent { return true }
        return api.contains { $0.state.hasContent }
    }

    var hasAnyTerminalSuccess: Bool {
        if let ai = ai, case .success = ai.state { return true }
        return api.contains { if case .success = $0.state { return true } else { return false } }
    }

    var allSegments: [ProviderSegment] {
        if let ai = ai { return api + [ai] }
        return api
    }

    /// Every segment in display order: `displayOrder` when set, else the
    /// user's service order.
    func ordered(by serviceOrder: [String]) -> [ProviderSegment] {
        let keys = displayOrder.isEmpty
            ? serviceOrder.compactMap(TranslationProviderID.init(rawValue:))
            : displayOrder
        return allSegments.sorted { a, b in
            (keys.firstIndex(of: a.id) ?? .max) < (keys.firstIndex(of: b.id) ?? .max)
        }
    }
}
