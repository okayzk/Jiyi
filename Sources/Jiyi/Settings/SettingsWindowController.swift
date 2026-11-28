// Modified by Targo contributors.
import AppKit
import Combine
import SwiftUI

/// The settings window, in the system's form: panes chosen in the toolbar,
/// each a SwiftUI column of grouped rows. Built when first asked for and
/// released when closed, so an idle menu-bar app holds no settings views.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    enum Pane: Int, CaseIterable {
        case general
        case appearance
        case translation
        case dictionary
        case shortcuts
        case advanced
        case about

        var title: String {
            switch self {
            case .general: return L.pick("General", "通用")
            case .appearance: return L.pick("Appearance", "外观")
            case .translation: return L.pick("Translation", "翻译")
            case .dictionary: return L.pick("Dictionary", "词典")
            case .shortcuts: return L.pick("Shortcuts", "快捷键")
            case .advanced: return L.pick("Advanced", "高级")
            case .about: return L.pick("About", "关于")
            }
        }

        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .appearance: return "paintbrush"
            case .translation: return "character.bubble"
            case .dictionary: return "book"
            case .shortcuts: return "keyboard"
            case .advanced: return "slider.horizontal.3"
            case .about: return "info.circle"
            }
        }

        var identifier: String {
            switch self {
            case .general: return "settings.general"
            case .appearance: return "settings.appearance"
            case .translation: return "settings.translation"
            case .dictionary: return "settings.dictionary"
            case .shortcuts: return "settings.shortcuts"
            case .advanced: return "settings.advanced"
            case .about: return "settings.about"
            }
        }
    }

    private let store: SettingsStore
    private let services: SettingsServices
    private let onQuit: () -> Void
    private var window: NSWindow?
    private var tabs: SettingsTabViewController?
    private var languageObserver: AnyCancellable?

    init(store: SettingsStore, services: SettingsServices, onQuit: @escaping () -> Void) {
        self.store = store
        self.services = services
        self.onQuit = onQuit
        super.init()
    }

    func show(_ pane: Pane? = nil) {
        let isNew = window == nil
        if isNew { build() }
        guard let window, let tabs else { return }
        if let pane {
            tabs.selectedTabViewItemIndex = pane.rawValue
        }
        if isNew {
            tabs.fitWindowToSelectedPane(animated: false)
            window.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let model = SettingsModel(store: store)
        let tabs = SettingsTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = []
        for pane in Pane.allCases {
            let root = SettingsPaneRoot(model: model, pane: pane, onQuit: onQuit)
                .environmentObject(services)
            let host = NSHostingController(rootView: root)
            host.sizingOptions = [.preferredContentSize]
            host.title = pane.title
            let item = NSTabViewItem(viewController: host)
            item.label = pane.title
            item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.title)
            item.identifier = pane.identifier
            tabs.addTabViewItem(item)
        }

        // A real initial size: panes laid out at zero width broke the menu
        // pickers' sizing.
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: SettingsStyle.paneWidth, height: 400), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setAccessibilityIdentifier("settings")
        window.contentViewController = tabs
        // Resolve the first pane's SwiftUI height before the window is sized,
        // so it opens at its final height instead of growing on screen.
        tabs.view.layoutSubtreeIfNeeded()
        tabs.view.layoutSubtreeIfNeeded()

        self.window = window
        self.tabs = tabs

        languageObserver = store.$configuration
            .map(\.uiLanguage)
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in self?.relabel() }
    }

    /// Tab labels and the window title are AppKit strings, so they don't
    /// follow the SwiftUI re-render when the interface language changes.
    private func relabel() {
        guard let tabs else { return }
        for (index, item) in tabs.tabViewItems.enumerated() {
            guard let pane = Pane(rawValue: index) else { continue }
            item.label = pane.title
            item.viewController?.title = pane.title
            item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.title)
        }
        if let pane = Pane(rawValue: tabs.selectedTabViewItemIndex) {
            window?.title = pane.title
        }
    }

    func windowWillClose(_ notification: Notification) {
        window?.makeFirstResponder(nil)
        // Let AppKit finish closing before the views are released.
        DispatchQueue.main.async { [weak self] in
            self?.languageObserver = nil
            self?.window?.contentViewController = nil
            self?.window = nil
            self?.tabs = nil
        }
    }
}
