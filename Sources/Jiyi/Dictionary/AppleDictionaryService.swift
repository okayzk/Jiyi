// Modified by Targo contributors.
import Foundation

/// Offline fallback backed by macOS's own dictionaries.
///
/// We look for the Simplified-Chinese ⇄ English dictionary that ships with
/// macOS (usually shown as 牛津英汉汉英词典 / "Oxford Chinese Dictionary").
/// The data stays on the device; no request leaves the machine.
///
/// Important constraints:
/// - DictionaryServices is a deprecated C API. Swift does not expose a module
///   for it, so we resolve the symbols with `dlopen`/`dlsym` instead of adding
///   a C target.
/// - `DCSCopyRecordsForSearchString` is a private record-level API. It gives us
///   the headword, which lets us reject pinyin collisions such as
///   `run → 闰`; the public `DCSCopyTextDefinition` cannot do that. This is
///   acceptable for the self-signed build, but it is not App Store-safe and
///   may break on any macOS update.
/// - Words and phrasal verbs only: for "take off" / "give up" it returns the
///   base word's record, from which the parser takes the phrasal verb's
///   section; idioms such as "a piece of cake" aren't searchable.
/// - The dictionary asset is not guaranteed to be installed. The caller must
///   treat a nil result as "fallback unavailable" and guide the user to
///   Dictionary.app → Settings.
final class AppleDictionaryService {
    static let shared = AppleDictionaryService()

    /// Short name used by the system dictionary bundle.
    private static let chineseEnglishShortName = "Simplified Chinese - English"
    /// Display-name fragment; localized system assets use the Chinese name.
    private static let chineseEnglishNameFragment = "牛津英汉汉英词典"

    private typealias CopyDictionariesFn = @convention(c) () -> Unmanaged<CFArray>?
    private typealias GetNameFn = @convention(c) (OpaquePointer?) -> Unmanaged<CFString>?
    private typealias GetShortNameFn = @convention(c) (OpaquePointer?) -> Unmanaged<CFString>?
    private typealias CopyRecordsFn = @convention(c) (OpaquePointer?, CFString, UInt64, Int64) -> Unmanaged<CFArray>?
    private typealias GetHeadwordFn = @convention(c) (UnsafeMutableRawPointer?) -> Unmanaged<CFString>?
    private typealias CopyDataFn = @convention(c) (UnsafeMutableRawPointer?, Int) -> Unmanaged<CFString>?

    private struct Functions {
        let copyDictionaries: CopyDictionariesFn
        let getName: GetNameFn
        let getShortName: GetShortNameFn
        let copyRecords: CopyRecordsFn
        let getHeadword: GetHeadwordFn
        let copyData: CopyDataFn
    }

    private var functions: Functions?
    /// Keeps the CFArray (and therefore each DCSDictionaryRef) alive while
    /// the pointer is in use. A DCSDictionaryRef is borrowed from this array.
    private var cachedDictionaries: NSArray?

    private init() {
        functions = Self.loadFunctions()
    }

    /// Record format 0: the entry's XHTML, a class on every part, which
    /// `AppleDictionaryParser` reads (3 would be one flat plain-text line).
    private static let recordFormat = 0

    // MARK: - Availability

    /// Display name of the installed Chinese-English dictionary, if any.
    func installedDictionaryName() -> String? {
        findDictionary()?.name
    }

    func isInstalled() -> Bool {
        findDictionary() != nil
    }

    // MARK: - Lookup

    /// The entry for a word or a phrasal verb ("take off"), parsed by
    /// `AppleDictionaryParser`. Nil when the dictionary is missing or has no
    /// record whose headword matches the query; idioms ("a piece of cake")
    /// aren't searchable at all.
    func lookup(_ word: String) -> DictionaryEntry? {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let dictionary = findDictionary(),
              let functions else {
            return nil
        }

        let query = normalize(trimmed)
        let records = functions.copyRecords(dictionary.ref, trimmed as CFString, 0, 0)?
            .takeRetainedValue() as NSArray? ?? []
        var documents: [String] = []
        for case let record as NSObject in records {
            let pointer = Unmanaged.passUnretained(record).toOpaque()
            guard let headword = functions.getHeadword(pointer)?.takeUnretainedValue() as String?,
                  normalize(headword) == query,
                  let data = functions.copyData(pointer, Self.recordFormat)?.takeRetainedValue() as String?,
                  !data.isEmpty else {
                continue
            }
            documents.append(data)
        }
        guard let entry = AppleDictionaryParser.entry(for: trimmed, records: documents) else { return nil }
        AppLogger.log("apple dict hit q=\(trimmed) records=\(documents.count) senses=\(entry.senses.count)")
        return entry
    }

    // MARK: - Dictionary discovery

    private func findDictionary() -> (name: String, shortName: String, ref: OpaquePointer)? {
        guard let functions,
              let dictionaries = functions.copyDictionaries()?.takeRetainedValue() as NSArray? else {
            return nil
        }
        cachedDictionaries = dictionaries
        for case let object as NSObject in dictionaries {
            let pointer = OpaquePointer(Unmanaged.passUnretained(object).toOpaque())
            let name = functions.getName(pointer)?.takeUnretainedValue() as String? ?? ""
            let shortName = functions.getShortName(pointer)?.takeUnretainedValue() as String? ?? ""
            if name.contains(Self.chineseEnglishNameFragment) || shortName == Self.chineseEnglishShortName {
                return (name, shortName, pointer)
            }
        }
        return nil
    }

    private func normalize(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Symbol loading

    private static func loadFunctions() -> Functions? {
        // DictionaryServices lives inside CoreServices and is not exposed as a
        // Swift module. Keep the handle open for the process lifetime.
        let path = "/System/Library/Frameworks/CoreServices.framework/"
            + "Frameworks/DictionaryServices.framework/DictionaryServices"
        guard let handle = dlopen(path, RTLD_NOW) else {
            AppLogger.log("apple dict: DictionaryServices unavailable")
            return nil
        }
        func symbol<T>(_ name: String, _ type: T.Type) -> T? {
            guard let pointer = dlsym(handle, name) else { return nil }
            return unsafeBitCast(pointer, to: T.self)
        }
        guard let copyDictionaries = symbol("DCSCopyAvailableDictionaries", CopyDictionariesFn.self),
              let getName = symbol("DCSDictionaryGetName", GetNameFn.self),
              let getShortName = symbol("DCSDictionaryGetShortName", GetShortNameFn.self),
              let copyRecords = symbol("DCSCopyRecordsForSearchString", CopyRecordsFn.self),
              let getHeadword = symbol("DCSRecordGetHeadword", GetHeadwordFn.self),
              let copyData = symbol("DCSRecordCopyData", CopyDataFn.self) else {
            AppLogger.log("apple dict: DictionaryServices symbols missing")
            return nil
        }
        return Functions(
            copyDictionaries: copyDictionaries,
            getName: getName,
            getShortName: getShortName,
            copyRecords: copyRecords,
            getHeadword: getHeadword,
            copyData: copyData
        )
    }
}
