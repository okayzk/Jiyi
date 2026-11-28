// Modified by Targo contributors.
import AppKit
import Carbon

extension AppDelegate {
    /// Entry point for `jiyi://` URLs. The bundled PopClip extension sends
    /// `jiyi://translate?text=<percent-encoded selection>`; `URLComponents`
    /// decodes it back to the original text, newlines included.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme?.lowercased() == Branding.namespace {
            handleTranslateURL(url)
        }
    }

    @objc func handleGetURLEvent(
        _ event: NSAppleEventDescriptor,
        withReplyEvent replyEvent: NSAppleEventDescriptor
    ) {
        guard let raw = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: raw) else {
            AppLogger.log("GURL event without a URL string")
            return
        }
        guard url.scheme?.lowercased() == Branding.namespace else { return }
        handleTranslateURL(url)
    }

    private func handleTranslateURL(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            AppLogger.log("\(Branding.englishName) url unparseable, ignoring")
            return
        }
        let route = components.host
            ?? components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        switch route {
        case "translate":
            let text = components.queryItems?.first(where: { $0.name == "text" })?.value ?? ""
            AppLogger.log("\(Branding.namespace)://translate received length=\(text.count)")
            translateText(text, bypassCache: false, showPanel: true, preservesLineBreaks: false)
        default:
            AppLogger.log("unhandled \(Branding.englishName) url route=\(route)")
        }
    }
}
