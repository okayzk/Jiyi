// Modified by Targo contributors.
import AppKit
import ServiceManagement
import SwiftUI

/// General: the login item, the menu bar icon, pinned notes, updates, and
/// the way to quit.
struct SettingsGeneralPage: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void
    var onQuit: () -> Void

    @ObservedObject private var updater = Updater.shared

    var body: some View {
        SettingsPage {
            SettingsSection {
                SettingsToggleRow(
                    title: L.pick("Open at Login", "登录时打开"),
                    subtitle: launchAtLoginSubtitle,
                    id: "settings.general.launchAtLogin",
                    isOn: $draft.launchAtLogin,
                    onChange: save
                )
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Hide Menu Bar Icon", "隐藏菜单栏图标"),
                    subtitle: L.pick("Open the app again to bring up settings.", "再次打开此应用可调出设置。"),
                    id: "settings.general.hideMenuBarIcon",
                    isOn: $draft.hideMenuBarIcon,
                    onChange: save
                )
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Show Notes on All Desktops", "便签在所有桌面显示"),
                    id: "settings.general.notesOnAllDesktops",
                    isOn: $draft.pinnedNoteFollowsAcrossSpaces,
                    onChange: save
                )
            }
            updatesSection
            Button(role: .destructive, action: onQuit) {
                Text(L.pick("Quit \(Branding.appName)", "退出 \(Branding.appName)"))
                    .foregroundStyle(.red)
            }
            .accessibilityIdentifier("settings.general.quit")
        }
    }

    /// Sparkle keeps the automatic-check flag in its own defaults, not in
    /// `AppConfiguration`, so it is saved at once and Reset leaves it alone.
    private var updatesSection: some View {
        SettingsSection {
            SettingsToggleRow(
                title: L.pick("Check for Updates Automatically", "自动检查更新"),
                subtitle: updater.isAvailable
                    ? L.pick("Once a day", "每天一次")
                    : L.pick("Only in the installed app", "仅安装后的 app 可用"),
                id: "settings.general.automaticUpdates",
                isOn: Binding(
                    get: { updater.automaticallyChecksForUpdates },
                    set: { updater.automaticallyChecksForUpdates = $0 }
                )
            )
            .disabled(!updater.isAvailable)
            SettingsRowDivider()
            SettingsRow(
                title: "\(Branding.appName) \(Branding.versionDisplay)",
                id: "settings.general.checkForUpdates"
            ) {
                Button(L.pick("Check for Updates…", "检查更新…")) {
                    updater.checkNow()
                }
                .disabled(!updater.canCheckForUpdates)
            }
        }
    }

    /// After `register()` macOS may park the item in `.requiresApproval`
    /// and wait for the user to switch it on in Login Items themselves.
    private var launchAtLoginSubtitle: String {
        if draft.launchAtLogin, SMAppService.mainApp.status == .requiresApproval {
            return L.pick(
                "Approve in System Settings → General → Login Items.",
                "请在系统设置 → 通用 → 登录项中批准。"
            )
        }
        return ""
    }
}
