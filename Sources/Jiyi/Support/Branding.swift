// Modified by Targo contributors.
import AppKit

/// Packaged apps read the public fields that build.sh copied from app.env.
/// Plain `swift run` has no app bundle, so it reads the same file in the checkout.
enum Branding {
    private static let development: [String: String] = {
        guard Bundle.main.bundleURL.pathExtension != "app" else { return [:] }
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        guard let text = try? String(contentsOf: root.appendingPathComponent("app.env"), encoding: .utf8) else { return [:] }
        var fields: [String: String] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let pair = line.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            if pair.count == 2, pair[1].first == "\"", pair[1].last == "\"" {
                fields[String(pair[0])] = String(pair[1].dropFirst().dropLast())
            }
        }
        return fields
    }()

    private static func value(_ plistKey: String, _ envKey: String) -> String? {
        Bundle.main.infoDictionary?[plistKey] as? String ?? development[envKey]
    }

    static let englishName = value("CFBundleName", "NAME") ?? ProcessInfo.processInfo.processName
    static let chineseName = value("AppChineseName", "NAME_ZH") ?? englishName
    static var appName: String { L.pick(englishName, chineseName) }
    /// Stable pinyin, not a display name: case is significant for the bundle and its data.
    static let alias = value("AppNameAlias", "NAME_ZH_ALIAS") ?? englishName
    /// Lowercase wire/storage prefix (URL schemes, defaults keys, model tags and logs).
    static let namespace = alias.lowercased()
    /// The three caches follow the bundle identity, never the localized display name.
    static let environmentPrefix = alias.uppercased()
    static let bundleIdentifier = Bundle.main.bundleIdentifier ?? development["BUNDLE_ID_PREFIX"].map { "\($0).\(alias)" } ?? alias
    static let contactEmail = value("AppContactEmail", "CONTACT_EMAIL")
    static let repositoryURL = (Bundle.main.infoDictionary?["AppRepositoryURL"] as? String
        ?? development["REPOSITORY"].map { "https://github.com/\($0)" }).flatMap(URL.init(string:))
    static var tagline: String { L.pick(value("AppTaglineEnglish", "TAGLINE_EN") ?? "", value("AppTaglineChinese", "TAGLINE_ZH") ?? "") }
    static var versionDisplay: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String).map { "v\($0)" } ?? "dev"
    }
    @MainActor static var icon: NSImage { NSApp.applicationIconImage }
}
