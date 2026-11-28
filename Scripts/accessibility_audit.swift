// Modified by Targo contributors.
// Reads every window of the built app the way VoiceOver and other assistive apps do,
// and lists what they could not use: a control without a name, a control or window
// without a stable identifier, a window with nothing in it, a result without actions.
// Run by Scripts/accessibility_audit.sh, which builds it; needs the Accessibility
// permission for the terminal (System Settings → Privacy & Security → Accessibility).
//
// Each surface is opened without a click or key press: the settings panes by
// JIYI_OPEN_SETTINGS at launch, the translation window by a jiyi:// URL. Translating
// needs the network and at least one working service.
import AppKit
import ApplicationServices

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    print("usage: accessibility_audit <app bundle>")
    exit(2)
}
let bundle = URL(fileURLWithPath: arguments[1])
guard let alias = Bundle(url: bundle)?.object(forInfoDictionaryKey: "AppNameAlias") as? String else {
    fatalError("Missing AppNameAlias in the target bundle")
}
let executable = bundle.appendingPathComponent("Contents/MacOS/\(bundle.deletingPathExtension().lastPathComponent)")
guard AXIsProcessTrusted() else {
    print("The terminal needs the Accessibility permission (System Settings → Privacy & Security → Accessibility).")
    exit(2)
}

// MARK: Reading the tree

func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func text(_ element: AXUIElement, _ name: String) -> String {
    guard let value = attribute(element, name), CFGetTypeID(value) == CFStringGetTypeID() else { return "" }
    return (value as! String).trimmingCharacters(in: .whitespacesAndNewlines)
}

/// What a person using VoiceOver would hear as the element's name.
func name(of element: AXUIElement) -> String {
    for key in [kAXTitleAttribute, kAXDescriptionAttribute] where !text(element, key).isEmpty {
        return text(element, key)
    }
    if let title = attribute(element, kAXTitleUIElementAttribute), CFGetTypeID(title) == AXUIElementGetTypeID() {
        let titleElement = title as! AXUIElement
        return text(titleElement, kAXValueAttribute).isEmpty ? text(titleElement, kAXTitleAttribute)
                                                            : text(titleElement, kAXValueAttribute)
    }
    return ""
}

func children(of element: AXUIElement) -> [AXUIElement] {
    (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}

func actionNames(of element: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
    return (names as? [String]) ?? []
}

/// Roles a person acts on; each needs a name and an identifier.
let controls: Set<String> = ["AXButton", "AXRadioButton", "AXCheckBox", "AXPopUpButton", "AXMenuButton",
                             "AXSlider", "AXTextField", "AXTextArea", "AXComboBox", "AXIncrementor", "AXLink"]

/// An identifier AppKit made up is not stable.
func hasIdentifier(_ element: AXUIElement) -> Bool {
    let identifier = text(element, kAXIdentifierAttribute)
    return !identifier.isEmpty && !identifier.hasPrefix("_NS:")
}

/// The settings toolbar, scroll bars and the close, minimise and zoom buttons belong
/// to the system.
let windowButtons: Set<String> = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
func isSystemPart(_ element: AXUIElement, path: [String]) -> Bool {
    path.contains { $0.hasPrefix("AXToolbar") || $0.hasPrefix("AXScrollBar") }
        || windowButtons.contains(text(element, kAXSubroleAttribute))
}

/// The segments of a segmented control have no identifiers of their own; the control has.
func isSegment(_ element: AXUIElement) -> Bool {
    guard text(element, kAXRoleAttribute) == "AXRadioButton",
          let parent = attribute(element, kAXParentAttribute), CFGetTypeID(parent) == AXUIElementGetTypeID() else { return false }
    return hasIdentifier(parent as! AXUIElement)
}

/// The first descendant with this identifier.
func descendant(of element: AXUIElement, identifier: String) -> AXUIElement? {
    for child in children(of: element) {
        if text(child, kAXIdentifierAttribute) == identifier { return child }
        if let found = descendant(of: child, identifier: identifier) { return found }
    }
    return nil
}

/// Result rows offer their buttons as named actions, so VoiceOver reaches them from
/// the row: Copy and Read Aloud once there is a result, Switch to … when the row
/// can switch.
func expectedResultActions(of row: AXUIElement) -> [String] {
    var expected: [String] = []
    if let copy = descendant(of: row, identifier: "tooltip.copy"),
       (attribute(copy, kAXEnabledAttribute) as? Bool) == true {
        expected += ["Copy", "Read Aloud"]
    }
    if descendant(of: row, identifier: "tooltip.switchService") != nil {
        expected.append("Switch to")
    }
    return expected
}

var problems: [String] = []

func audit(_ element: AXUIElement, path: [String], scenario: String) {
    let role = text(element, kAXRoleAttribute)
    let label = name(of: element)
    let here = path + [label.isEmpty ? role : "\(role) “\(label)”"]
    let location = "\(scenario): " + here.joined(separator: " › ")
    let acts = actionNames(of: element).filter { !["AXShowMenu", "AXScrollToVisible", "AXRaise"].contains($0) }
    let actionable = controls.contains(role) || (role == "AXImage" && !acts.isEmpty)
    if actionable && !isSystemPart(element, path: path) {
        if label.isEmpty { problems.append("\(location): no name") }
        if !hasIdentifier(element) && !isSegment(element) { problems.append("\(location): no identifier") }
    }
    let identifier = text(element, kAXIdentifierAttribute)
    if identifier.hasPrefix("tooltip.result.") {
        // Custom actions are listed by their names after a "Name:" prefix.
        let custom = actionNames(of: element).map { $0.components(separatedBy: "\n").first ?? $0 }
        for action in expectedResultActions(of: element) where !custom.contains(where: { $0.contains(action) }) {
            problems.append("\(location): no “\(action)” action")
        }
    }
    for child in children(of: element) { audit(child, path: here, scenario: scenario) }
}

func windows(of pid: pid_t) -> [AXUIElement] {
    (attribute(AXUIElementCreateApplication(pid), kAXWindowsAttribute) as? [AXUIElement]) ?? []
}

func auditWindows(of pid: pid_t, scenario: String) -> Int {
    let all = windows(of: pid)
    for window in all {
        let title = text(window, kAXTitleAttribute)
        let identifier = text(window, kAXIdentifierAttribute)
        let label = "AXWindow “\(title.isEmpty ? identifier : title)”"
        if !hasIdentifier(window) { problems.append("\(scenario): \(label): no identifier") }
        if children(of: window).isEmpty { problems.append("\(scenario): \(label): nothing in it") }
        audit(window, path: [], scenario: scenario)
    }
    return all.count
}

// MARK: Running each surface

/// Every running copy of this bundle, so the audit owns the only one.
func runningCopies() -> [NSRunningApplication] {
    NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.standardizedFileURL == bundle.standardizedFileURL }
}

func waitUntil(_ seconds: Double, _ done: () -> Bool) {
    let deadline = Date().addingTimeInterval(seconds)
    while !done() && Date() < deadline { Thread.sleep(forTimeInterval: 0.25) }
}

func launch(environment extra: [String: String]) -> Process {
    let app = Process()
    app.executableURL = executable
    app.environment = ProcessInfo.processInfo.environment.merging(extra) { $1 }
    app.standardOutput = FileHandle.nullDevice
    app.standardError = FileHandle.nullDevice
    try! app.run()
    // Until the app answers, then a moment for it to settle.
    waitUntil(6) { NSRunningApplication(processIdentifier: app.processIdentifier)?.isFinishedLaunching == true }
    Thread.sleep(forTimeInterval: 0.5)
    return app
}

func stop(_ app: Process) {
    app.terminate()
    app.waitUntilExit()
}

/// Sends a jiyi:// URL to this bundle (not to another copy LaunchServices knows).
func openURL(_ url: String) {
    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = ["-a", bundle.path, url]
    try! open.run()
    open.waitUntilExit()
}

let wasRunning = !runningCopies().isEmpty
runningCopies().forEach { $0.terminate() }
waitUntil(5) { runningCopies().isEmpty }

let panes = ["general", "appearance", "translation", "dictionary", "shortcuts", "advanced", "about"]
var surfaces = 0
for pane in panes {
    let scenario = "Settings: \(pane)"
    let app = launch(environment: ["\(alias.uppercased())_OPEN_SETTINGS": pane])
    waitUntil(4) { !windows(of: app.processIdentifier).isEmpty }
    Thread.sleep(forTimeInterval: 0.5)
    if auditWindows(of: app.processIdentifier, scenario: scenario) == 0 { problems.append("\(scenario): no window to read") }
    surfaces += 1
    stop(app)
}

/// A sentence gets every automatic service; a word gets the dictionary card.
let translations = [
    ("Translation: sentence", "The quick brown fox jumps over the lazy dog."),
    ("Translation: word", "serendipity")
]
let app = launch(environment: [:])
for (scenario, source) in translations {
    let query = source.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)!
    openURL("\(alias.lowercased())://translate?text=\(query)")
    waitUntil(4) { !windows(of: app.processIdentifier).isEmpty }
    // Long enough for the services to answer: rows still loading have fewer controls.
    Thread.sleep(forTimeInterval: 5)
    if auditWindows(of: app.processIdentifier, scenario: scenario) == 0 { problems.append("\(scenario): no window to read") }
    surfaces += 1
}
stop(app)

if wasRunning {
    NSWorkspace.shared.openApplication(at: bundle, configuration: NSWorkspace.OpenConfiguration())
    Thread.sleep(forTimeInterval: 1)
}

if problems.isEmpty {
    print("Accessibility audit: every control has a name and an identifier (\(surfaces) surfaces).")
    exit(0)
}
problems.forEach { print($0) }
print("\(problems.count) problem(s).")
exit(1)
