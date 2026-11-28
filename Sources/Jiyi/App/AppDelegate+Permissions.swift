// Modified by Targo contributors.
import Foundation

extension AppDelegate {
    /// The hotkey tap can't start without Accessibility, so a fresh install
    /// would otherwise ignore ⌥D in complete silence. Prompt at most once per
    /// app version, so a user who declined isn't nagged on every launch but
    /// hears about it again after an update. Settings opens alongside so the
    /// permission rows are in view.
    func promptForAccessibilityIfNeeded() {
        guard !PermissionChecker.isAccessibilityTrusted else { return }
        let key = "\(Branding.namespace).accessibilityPromptedVersion"
        let version = Branding.versionDisplay
        guard UserDefaults.standard.string(forKey: key) != version else { return }
        UserDefaults.standard.set(version, forKey: key)
        AppLogger.log("accessibility missing on launch, prompting (version=\(version))")
        PermissionChecker.requestAccessibility()
        settingsWindowController.show(.shortcuts)
    }

    /// Attempt to bring up the global hotkey tap. Silent — if it fails
    /// (most commonly because Accessibility is not granted), we log once
    /// and return. The user discovers the issue through the permissions
    /// section of the settings panel, which is the canonical place to
    /// manage grants.
    func ensureHotKeyMonitorRunning() {
        if hotKeyMonitor.start() {
            didLogMissingPermission = false
            return
        }

        if !didLogMissingPermission {
            AppLogger.log("hotkey monitor unavailable; accessibility permission required")
            didLogMissingPermission = true
        }
    }

    func startAccessibilityWatch() {
        accessibilityWatchTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.hotKeyMonitor.reenableIfNeeded()
                if self.hotKeyMonitor.eventTap == nil {
                    self.ensureHotKeyMonitorRunning()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        accessibilityWatchTimer = timer
    }
}
