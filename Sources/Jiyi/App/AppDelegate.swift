// Modified by Targo contributors.
import AppKit
import Carbon
import Combine
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let settingsStore = SettingsStore()
    private let selectedTextProvider = SelectedTextProvider()
    lazy var viewModel = TranslatorViewModel(
        settingsStore: settingsStore,
        services: Self.sessionServices(selection: selectedTextProvider)
    )
    lazy var panelController: FloatingPanelController = FloatingPanelController(
        viewModel: viewModel,
        onRefresh: { [weak self] sourceText in
            self?.translateText(sourceText, bypassCache: true)
        },
        onOpenSettings: { [weak self] in
            self?.openSettings()
        },
        onSubmitInput: { [weak self] text in
            self?.translateText(text, bypassCache: false, preservesLineBreaks: true)
        }
    )
    lazy var settingsWindowController = SettingsWindowController(
        store: settingsStore, services: Self.settingsServices(),
        onQuit: { NSApp.terminate(nil) }
    )
    private lazy var statusBarController = StatusBarController(
        configuration: { [weak self] in self?.settingsStore.configuration ?? .defaultConfig },
        actions: StatusBarController.Actions(
            translateSelection: { [weak self] in self?.translateSelection() },
            translateScreenshot: { [weak self] in self?.translateScreenshot() },
            typeToTranslate: { [weak self] in self?.panelController.showInput(anchor: .mouse) },
            openSettings: { [weak self] in self?.openSettings() },
            checkForUpdates: { Updater.shared.checkNow() },
            quit: { NSApp.terminate(nil) }
        )
    )
    let screenshotProvider = ScreenshotProvider()
    let hotKeyMonitor = GlobalHotKeyMonitor()
    private var cancellables = Set<AnyCancellable>()
    var accessibilityWatchTimer: Timer?
    var didLogMissingPermission = false
    var currentTranslationTask: Task<Void, Never>?
    var currentScreenshotTask: Task<Void, Never>?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Custom URL schemes arrive as `GURL` Apple Events. Registering the
        // handler explicitly is more reliable than relying on AppKit's
        // default routing to `application(_:open:)`, and it also covers a
        // cold launch: the event can arrive before didFinishLaunching.
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURLEvent(_:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLogger.log("\(Branding.englishName) launched pid=\(ProcessInfo.processInfo.processIdentifier) ax=\(PermissionChecker.isAccessibilityTrusted)")
        NSApp.setActivationPolicy(.accessory)
        L.override = settingsStore.configuration.uiLanguage
        applyAppearance(settingsStore.configuration.appearanceMode)
        configureMainMenu()
        _ = statusBarController
        statusBarController.setIconVisible(!settingsStore.configuration.hideMenuBarIcon)
        configureHotKeys(settingsStore.configuration)
        hotKeyMonitor.onEscape = { [weak self] in
            self?.panelController.closeIfVisible() ?? false
        }
        hotKeyMonitor.onModifierDown = { [weak self] in
            self?.prewarmOnModifier()
        }
        ensureHotKeyMonitorRunning()
        promptForAccessibilityIfNeeded()
        startAccessibilityWatch()
        AppLogger.log("permissions snapshot ax=\(PermissionChecker.isAccessibilityTrusted) screen=\(PermissionChecker.isScreenRecordingTrusted)")
        prewarmAllProviders(settingsStore.configuration)
        applyCacheSettings(settingsStore.configuration)
        applyLaunchAtLogin(settingsStore.configuration.launchAtLogin)
        // Sparkle checks on its own schedule (once a day) once started.
        Updater.shared.start()
        // Scripts/accessibility_audit.swift opens each pane this way, so it
        // reads every pane without clicking the toolbar.
        if let name = ProcessInfo.processInfo.environment["\(Branding.environmentPrefix)_OPEN_SETTINGS"],
           let pane = SettingsWindowController.Pane.allCases.first(where: { $0.identifier == "settings.\(name)" }) {
            settingsWindowController.show(pane)
        }

        settingsStore.$configuration
            .dropFirst()
            .sink { [weak self] configuration in
                L.override = configuration.uiLanguage
                self?.configureMainMenu()
                self?.configureHotKeys(configuration)
                self?.ensureHotKeyMonitorRunning()
                self?.applyAppearance(configuration.appearanceMode)
                self?.applyCacheSettings(configuration)
                self?.applyLaunchAtLogin(configuration.launchAtLogin)
                self?.statusBarController.setIconVisible(!configuration.hideMenuBarIcon)
                self?.prewarmAllProviders(configuration)
            }
            .store(in: &cancellables)
    }

    /// Launching Targo again while it is already running (Finder double
    /// click, Dock / Spotlight, `open -a`) sends a reopen event. The app is
    /// menu-bar-only, so there is no window to bring forward — use the
    /// event as a settings entry point instead. This also keeps settings
    /// reachable when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        AppLogger.log("applicationShouldHandleReopen -> open settings")
        openSettings()
        return true
    }

    /// Sync the login-item registration with the setting. Idempotent: only
    /// touches SMAppService when the desired state differs from the current
    /// one, so every unrelated settings save doesn't hit the service.
    private func applyLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        let registered = service.status == .enabled || service.status == .requiresApproval
        guard enabled != registered else { return }
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            AppLogger.log("launch at login \(enabled ? "registered" : "unregistered") status=\(service.status.rawValue)")
        } catch {
            // Expected for `swift run` builds (no bundle to register).
            AppLogger.log("launch at login \(enabled ? "register" : "unregister") failed: \(error)")
        }
    }

    private func applyCacheSettings(_ configuration: AppConfiguration) {
        TranslationCache.shared.configure(
            enabled: configuration.cacheEnabled,
            ttlDays: configuration.cacheTTLDays,
            maxEntries: configuration.cacheMaxEntries
        )
    }

    /// Prewarm every enabled provider's underlying HTTP host. Each one
    /// dedupes pooled URLSession connections on its own, so calling more
    /// than we need is cheap. Disabled providers are skipped to avoid
    /// pinging hosts the user doesn't want contacted. Also pre-warms
    /// Vision OCR's model load when the user has the OCR mode on, so the
    /// first screenshot translation doesn't pay the ~200ms cold-start.
    private func prewarmAllProviders(_ configuration: AppConfiguration) {
        lastPrewarmAt = Date()
        if configuration.aiEnabled {
            OpenAICompatibleClient.prewarm(configuration: configuration)
        }
        for kind in configuration.enabledAPIProviderKinds {
            switch kind {
            case .google:
                GoogleProvider.prewarm()
            case .microsoft:
                MicrosoftProvider.prewarm()
            case .deepl:
                DeepLProvider.prewarm()
            case .system, .ai:
                break
            }
        }
        if configuration.screenshotUseVisionOCR {
            VisionOCRService.prewarm()
        }
    }

    private var lastPrewarmAt: Date = .distantPast

    /// Pressing the hotkey's modifier is the last moment before a
    /// translation, so warm the pooled connections right there. Throttled
    /// because ⌥ is also just a typing key; two minutes stays under typical
    /// server idle timeouts. Replaces a permanent 4-minute timer that kept
    /// pinging Google / Microsoft / the AI endpoint while the Mac sat idle.
    private func prewarmOnModifier() {
        guard Date().timeIntervalSince(lastPrewarmAt) > 120 else { return }
        prewarmAllProviders(settingsStore.configuration)
    }

    private func applyAppearance(_ mode: AppearanceMode) {
        switch mode {
        case .auto:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppLogger.log("\(Branding.englishName) terminating")
        NSAppleEventManager.shared().removeEventHandler(
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
        accessibilityWatchTimer?.invalidate()
        accessibilityWatchTimer = nil
        currentTranslationTask?.cancel()
        currentScreenshotTask?.cancel()
        hotKeyMonitor.stop()
    }
}
