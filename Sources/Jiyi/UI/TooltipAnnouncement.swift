import AppKit

/// What VoiceOver says when the tooltip's answer lands. The tooltip never
/// takes focus, so without an announcement a VoiceOver user would not know
/// the translation is there. Only VoiceOver speaks these; for everyone else
/// posting one does nothing.
enum TooltipAnnouncement {
    /// A dictionary entry read as its headword and first sense.
    static func text(for entry: DictionaryEntry) -> String {
        if let sense = entry.senses.first {
            let meanings = sense.meanings.prefix(3).joined(separator: L.pick("; ", "；"))
            return "\(entry.headword), \(sense.partOfSpeech) \(meanings)"
        }
        let raw = (entry.rawText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? entry.headword : "\(entry.headword), \(raw.prefix(120))"
    }

    static func post(_ text: String) {
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue
            ]
        )
    }
}
