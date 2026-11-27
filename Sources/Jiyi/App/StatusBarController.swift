import AppKit

/// The menu bar item and its menu. Every entry calls back into
/// `AppDelegate`; the menu is rebuilt each time it opens so its titles follow
/// the interface language and its shortcuts follow the configured hotkeys.
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    struct Actions {
        var translateSelection: () -> Void
        var translateScreenshot: () -> Void
        var typeToTranslate: () -> Void
        var openSettings: () -> Void
        var checkForUpdates: () -> Void
        var quit: () -> Void
    }

    private let statusItem: NSStatusItem
    private let configuration: () -> AppConfiguration
    private let actions: Actions
    private let menu = NSMenu()

    init(configuration: @escaping () -> AppConfiguration, actions: Actions) {
        self.configuration = configuration
        self.actions = actions
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            // Plain "Jiyi" text until the app has a menu bar glyph.
            button.title = Branding.appName
            button.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
            button.setAccessibilityIdentifier("statusItem")
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    /// Show or hide the menu bar item. While hidden, launching the app again
    /// opens settings (`applicationShouldHandleReopen`).
    func setIconVisible(_ visible: Bool) {
        guard statusItem.isVisible != visible else { return }
        statusItem.isVisible = visible
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let configuration = configuration()
        menu.removeAllItems()
        menu.addItem(item(
            L.pick("Translate Selection", "翻译选中文字"),
            id: "menu.translateSelection",
            shortcut: configuration.textHotKey,
            action: #selector(translateSelection)
        ))
        menu.addItem(item(
            L.pick("Translate Screenshot", "截图翻译"),
            id: "menu.translateScreenshot",
            shortcut: configuration.screenshotHotKey,
            action: #selector(translateScreenshot)
        ))
        menu.addItem(item(
            L.pick("Type to Translate…", "输入翻译…"),
            id: "menu.typeToTranslate",
            action: #selector(typeToTranslate)
        ))
        menu.addItem(.separator())
        menu.addItem(item(
            L.pick("Settings…", "设置…"),
            id: "menu.settings",
            key: ",",
            action: #selector(openSettings)
        ))
        let updates = item(
            L.pick("Check for Updates…", "检查更新…"),
            id: "menu.checkForUpdates",
            action: #selector(checkForUpdates)
        )
        updates.isEnabled = Updater.shared.canCheckForUpdates
        menu.addItem(updates)
        menu.addItem(.separator())
        menu.addItem(item(
            L.pick("Quit \(Branding.appName)", "退出 \(Branding.appName)"),
            id: "menu.quit",
            key: "q",
            action: #selector(quit)
        ))
    }

    private func item(
        _ title: String,
        id: String,
        key: String = "",
        shortcut: KeyboardShortcutConfig? = nil,
        action: Selector
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        item.setAccessibilityIdentifier(id)
        // Text only. AppKit gives standard items such as Settings… an icon
        // of its own unless told not to.
        if #available(macOS 27.0, *) {
            #if canImport(AppKit, _version: 2700)
            item.preferredImageVisibility = .hidden
            #else
            // Older SDKs can still set NSMenuItemImageVisibilityHidden on macOS 27.
            item.setValue(2, forKey: "preferredImageVisibility")
            #endif
        }
        if let shortcut, let equivalent = shortcut.menuKeyEquivalent {
            item.keyEquivalent = equivalent
            item.keyEquivalentModifierMask = shortcut.menuModifierMask
        }
        return item
    }

    @objc private func translateSelection() { actions.translateSelection() }
    @objc private func translateScreenshot() { actions.translateScreenshot() }
    @objc private func typeToTranslate() { actions.typeToTranslate() }
    @objc private func openSettings() { actions.openSettings() }
    @objc private func checkForUpdates() { actions.checkForUpdates() }
    @objc private func quit() { actions.quit() }
}
