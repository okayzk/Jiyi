import Foundation

/// Turns the macOS Oxford Chinese dictionary's records (DictionaryServices
/// format 0, XHTML with a class on every part) into the same structured
/// entry Youdao gives: senses by part of speech, examples, phrases.
///
/// The parts used:
///   - `prx` / `ph`: a pronunciation, with `dialect` BrE or AmE;
///   - `gramb`: one part of speech, named by its `ps`;
///   - `semb`: one sense; senses nest, so each takes only its own `trg`;
///   - `trg`: a translation, `trans` the Chinese (`ty_pinyin` its pinyin,
///     left out) and `ind` an English hint at which sense it is;
///   - `exg`: an example, `ex` or `con` the English and `trg` its Chinese;
///   - `pvsec` / `pv`: a phrasal verb with its own `gramb`s. A search for
///     "take off" returns the whole "take" record, so a phrase's entry is
///     its `pvsec`.
enum AppleDictionaryParser {
    static func entry(for query: String, records: [String]) -> DictionaryEntry? {
        let documents = records.compactMap { try? XMLDocument(xmlString: $0, options: []) }
        let isPhrase = query.split(whereSeparator: \.isWhitespace).count > 1
        let target = normalize(query)

        var phonetics: [DictionaryEntry.Phonetic] = []
        var senses: [DictionaryEntry.Sense] = []
        var examples: [DictionaryEntry.Example] = []
        var phrases: [DictionaryEntry.Phrase] = []

        for document in documents {
            guard let root = document.rootElement() else { continue }
            // A phrase's record is its base word's, with that word's
            // pronunciation; the card reads a phrase with a system voice.
            if phonetics.isEmpty, !isPhrase {
                phonetics = parsePhonetics(in: root)
            }
            let scope: XMLElement
            if isPhrase {
                // The phrasal verb's own section, if this record has it.
                guard let section = descendants(of: root, where: { hasClass($0, "pvsec") }).first(where: { section in
                    descendants(of: section, where: { hasClass($0, "pv") }).first.map { normalize(text($0)) } == target
                }) else { continue }
                scope = section
            } else {
                scope = root
            }
            // Parts of speech; a phrasal verb with one may hang its senses
            // straight under its section.
            var grambs = descendants(of: scope, where: { hasClass($0, "gramb") }, skipping: { !isPhrase && hasClass($0, "pvsec") })
            if grambs.isEmpty, isPhrase { grambs = [scope] }
            for gramb in grambs {
                let sense = parseSense(gramb)
                examples += parseExamples(in: gramb)
                guard !sense.meanings.isEmpty else { continue }
                // One group per part of speech, as Youdao has: phrasal verbs
                // and homographs ("bank" of a river, of money) repeat them.
                if let index = senses.firstIndex(where: { $0.partOfSpeech == sense.partOfSpeech }) {
                    senses[index].meanings += sense.meanings
                } else {
                    senses.append(sense)
                }
            }
            if !isPhrase {
                phrases += descendants(of: root, where: { hasClass($0, "pvsec") }).compactMap(parsePhrase)
            }
        }
        guard !senses.isEmpty else { return nil }
        return DictionaryEntry(
            headword: query,
            phonetics: phonetics,
            senses: senses,
            examples: Array(examples.prefix(12)),
            phrases: Array(phrases.prefix(12)),
            related: [],
            tags: [],
            rawText: nil,
            source: .apple
        )
    }

    // MARK: - Parts

    private static func parsePhonetics(in root: XMLElement) -> [DictionaryEntry.Phonetic] {
        var seen = Set<String>()
        return descendants(of: root, where: { hasClass($0, "prx") }).compactMap { prx in
            let dialect = prx.attribute(forName: "dialect")?.stringValue
            guard let accent = dialect == "BrE" ? "UK" : dialect == "AmE" ? "US" : nil,
                  seen.insert(accent).inserted,
                  let ph = descendants(of: prx, where: { hasClass($0, "ph") }).first else { return nil }
            let value = text(ph)
            return value.isEmpty ? nil : .init(accent: accent, text: value, audioURL: nil)
        }
    }

    /// One part of speech: each sense with a translation of its own becomes
    /// a meaning, "(hint) 译文；译文".
    private static func parseSense(_ gramb: XMLElement) -> DictionaryEntry.Sense {
        let partOfSpeech = descendants(of: gramb, where: { hasClass($0, "ps") }).first.map { abbreviate(text($0)) } ?? ""
        var holders = descendants(of: gramb, where: { hasClass($0, "semb") })
        // A part of speech with a single sense carries its translation itself.
        if holders.isEmpty { holders = [gramb] }
        let meanings = holders.compactMap { holder -> String? in
            // Only this sense's own translations: not its examples', not its
            // sub-senses'.
            let translations = descendants(of: holder, where: { hasClass($0, "trg") }, skipping: {
                hasClass($0, "exg") || ($0 !== holder && hasClass($0, "semb"))
            }).compactMap(meaning)
            if !translations.isEmpty { return translations.joined(separator: "；") }
            // A sense given only as a set phrase: "to look forward to sth 期待".
            return descendants(of: holder, where: { hasClass($0, "exg") }, skipping: {
                $0 !== holder && hasClass($0, "semb")
            }).lazy.compactMap { exg -> String? in
                guard let phrase = descendants(of: exg, where: { hasClass($0, "con") }).first.map(text),
                      !phrase.isEmpty else { return nil }
                let chinese = chineseText(in: exg)
                return chinese.isEmpty ? nil : "\(phrase) \(chinese)"
            }.first
        }
        return .init(partOfSpeech: partOfSpeech, meanings: meanings)
    }

    private static func meaning(_ trg: XMLElement) -> String? {
        let chinese = chineseText(in: trg)
        guard !chinese.isEmpty else { return nil }
        let hint = descendants(of: trg, where: { hasClass($0, "ind") }).first.map(text) ?? ""
        return hint.isEmpty ? chinese : "(\(hint)) \(chinese)"
    }

    private static func parseExamples(in gramb: XMLElement) -> [DictionaryEntry.Example] {
        descendants(of: gramb, where: { hasClass($0, "exg") }).compactMap { exg in
            guard let english = descendants(of: exg, where: { hasClass($0, "ex") || hasClass($0, "con") }).first.map(text),
                  !english.isEmpty else { return nil }
            let chinese = chineseText(in: exg)
            return chinese.isEmpty ? nil : .init(source: english, translation: chinese)
        }
    }

    private static func parsePhrase(_ section: XMLElement) -> DictionaryEntry.Phrase? {
        guard let headword = descendants(of: section, where: { hasClass($0, "pv") }).first.map(text), !headword.isEmpty,
              let first = descendants(of: section, where: { hasClass($0, "trg") }, skipping: { hasClass($0, "exg") })
                .lazy.compactMap(meaning).first else { return nil }
        return .init(headword: headword, translation: first)
    }

    /// The Chinese of a translation or example, without its pinyin.
    private static func chineseText(in node: XMLElement) -> String {
        descendants(of: node, where: { hasClass($0, "trans") && !hasClass($0, "ty_pinyin") })
            .map(text)
            .filter { !$0.isEmpty }
            .joined(separator: "，")
    }

    /// Oxford spells parts of speech out; the card shows them as Youdao does.
    private static func abbreviate(_ partOfSpeech: String) -> String {
        let names = [
            "noun": "n.", "plural noun": "pl. n.", "transitive verb": "vt.", "intransitive verb": "vi.",
            "verb": "v.", "reflexive verb": "v.", "modal verb": "modal v.", "auxiliary verb": "aux. v.",
            "adjective": "adj.", "adverb": "adv.", "preposition": "prep.", "conjunction": "conj.",
            "pronoun": "pron.", "determiner": "det.", "exclamation": "int.", "abbreviation": "abbr.",
            "number": "num."
        ]
        return names[partOfSpeech] ?? partOfSpeech
    }

    // MARK: - Tree helpers
    //
    // Walked by hand: XMLNode's XPath from an element (".//x") also returns
    // matches after the element, not only inside it.

    private static func hasClass(_ element: XMLElement, _ name: String) -> Bool {
        (element.attribute(forName: "class")?.stringValue ?? "").split(separator: " ").contains { $0 == name }
    }

    /// Elements under `node` (itself included) that match, in document
    /// order, not entering subtrees `skipping` names (other than `node`).
    private static func descendants(
        of node: XMLElement,
        where matches: (XMLElement) -> Bool,
        skipping skips: (XMLElement) -> Bool = { _ in false }
    ) -> [XMLElement] {
        var found: [XMLElement] = []
        func visit(_ element: XMLElement, isRoot: Bool) {
            if !isRoot, skips(element) { return }
            if !isRoot, matches(element) { found.append(element) }
            for case let child as XMLElement in element.children ?? [] {
                visit(child, isRoot: false)
            }
        }
        visit(node, isRoot: true)
        return found
    }

    /// The words of a part, without the separators the dictionary marks as
    /// `gp` ("(", ") ", " | ", "; ").
    private static func text(_ node: XMLNode) -> String {
        func collect(_ node: XMLNode) -> String {
            if let element = node as? XMLElement {
                if hasClass(element, "gp") { return "" }
                return (element.children ?? []).map(collect).joined()
            }
            return node.kind == .text ? (node.stringValue ?? "") : ""
        }
        return collect(node).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
