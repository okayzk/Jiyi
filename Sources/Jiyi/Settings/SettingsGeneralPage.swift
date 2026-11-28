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

    /// Sparkle keeps these in its own defaults, not in `AppConfiguration`, so
    /// they are saved at once and Reset leaves them alone. Never hides the
    /// interval; Check for Updates stays available underneath.
    private var updatesSection: some View {
        SettingsSection {
            SettingsRow(
                title: L.pick("Automatic Updates", "自动更新"),
                subtitle: updater.isAvailable ? nil : L.pick("Only in the installed app", "仅安装后的 app 可用"),
                id: "settings.general.updatePolicy"
            ) {
                Picker(L.pick("Automatic Updates", "自动更新"), selection: Binding(
                    get: { updater.policy },
                    set: { updater.policy = $0 }
                )) {
                    Text(L.pick("Never", "从不")).tag(UpdatePolicy.manual)
                    Text(L.pick("Check and Ask to Install", "检查后询问")).tag(UpdatePolicy.ask)
                    Text(L.pick("Install Automatically", "自动下载并安装")).tag(UpdatePolicy.automatic)
                }
                .labelsHidden()
                .fixedSize()
            }
            .disabled(!updater.isAvailable)
            if updater.policy != .manual {
                SettingsRowDivider()
                SettingsRow(title: L.pick("Check", "检查频率"), id: "settings.general.updateInterval") {
                    Picker(L.pick("Check", "检查频率"), selection: Binding(
                        get: { updater.interval },
                        set: { updater.interval = $0 }
                    )) {
                        Text(L.pick("Every Day", "每天")).tag(UpdatePolicy.intervals[0])
                        Text(L.pick("Every Week", "每周")).tag(UpdatePolicy.intervals[1])
                        Text(L.pick("Every Month", "每月")).tag(UpdatePolicy.intervals[2])
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
            SettingsRowDivider()
            // The version is on the About page; here only the button.
            HStack {
                Spacer(minLength: 0)
                Button(L.pick("Check for Updates…", "检查更新…")) {
                    updater.checkNow()
                }
                .disabled(!updater.canCheckForUpdates)
                .accessibilityIdentifier("settings.general.checkForUpdates")
            }
            .padding(.vertical, SettingsStyle.rowVerticalPadding)
            .frame(minHeight: SettingsStyle.rowMinHeight)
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
