// Modified by Targo contributors.
import AppKit
import Carbon
import SwiftUI

/// Shortcuts: the two global hotkeys and the permissions they depend on.
/// Owns the hotkey recording and permission polling state.
struct SettingsShortcutsPage: View {
    @EnvironmentObject private var services: SettingsServices
    @Binding var draft: AppConfiguration
    var save: () -> Void

    private enum Target: Equatable {
        case text
        case screenshot
    }

    @State private var accessibilityTrusted = PermissionChecker.isAccessibilityTrusted
    @State private var screenRecordingTrusted = PermissionChecker.isScreenRecordingTrusted
    /// When another app turns on Secure Keyboard Entry, the hotkeys stop
    /// arriving even with every permission granted; polling this lets the
    /// pane say where to look.
    @State private var secureInputActive = IsSecureEventInputEnabled()
    @State private var recordingTarget: Target?
    @State private var shortcutMonitor: Any?
    @State private var permissionPollTask: Task<Void, Never>?

    var body: some View {
        SettingsPage {
            if secureInputActive {
                SettingsNotice(
                    text: L.pick(
                        "macOS Secure Keyboard Entry is on. Common causes: 1Password autofill, Terminal, or a focused password field.",
                        "macOS 安全键盘输入已开启。常见原因：1Password 自动填充、终端、正在输入的密码框。"
                    ),
                    title: L.pick("Another app is blocking the shortcuts", "快捷键被其他 App 拦截"),
                    style: .warning
                )
            }
            SettingsSection {
                shortcutRow(
                    L.pick("Translate Selection", "翻译选中文字"),
                    id: "settings.shortcuts.text",
                    shortcut: draft.textHotKey,
                    target: .text
                )
                SettingsRowDivider()
                shortcutRow(
                    L.pick("Translate Screenshot", "截图翻译"),
                    id: "settings.shortcuts.screenshot",
                    shortcut: draft.screenshotHotKey,
                    target: .screenshot
                )
            }
            SettingsSection(title: L.pick("Permissions", "权限")) {
                SettingsPermissionRow(
                    title: L.pick("Accessibility", "辅助功能"),
                    requirement: L.pick("Needed for the shortcuts and selected text", "快捷键和读取选中文字需要"),
                    granted: accessibilityTrusted,
                    id: "settings.shortcuts.accessibility",
                    openSettings: PermissionChecker.openAccessibilitySettings
                )
                SettingsRowDivider()
                SettingsPermissionRow(
                    title: L.pick("Screen Recording", "屏幕录制"),
                    requirement: L.pick("Needed for screenshot translation", "截图翻译需要"),
                    granted: screenRecordingTrusted,
                    id: "settings.shortcuts.screenRecording",
                    openSettings: PermissionChecker.openScreenRecordingSettings
                )
            }
        }
        .onAppear {
            refreshPermissionStatus()
            startPermissionPolling()
        }
        .onDisappear {
            stopRecording()
            permissionPollTask?.cancel()
            permissionPollTask = nil
        }
    }

    // MARK: - Hotkey recording

    private func shortcutRow(
        _ title: String,
        id: String,
        shortcut: KeyboardShortcutConfig,
        target: Target
    ) -> some View {
        let isRecording = recordingTarget == target
        return SettingsRow(title: title, id: id) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    beginRecording(target)
                }
            } label: {
                Text(isRecording ? L.pick("Type Shortcut…", "按下快捷键…") : shortcut.displayName)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(isRecording ? Color.accentColor : .primary)
                    .frame(minWidth: 96)
            }
            .accessibilityLabel(title)
            .accessibilityValue(isRecording ? L.pick("Recording, press the new shortcut", "正在录制，请按下新快捷键") : shortcut.displayName)
            .accessibilityHint(L.pick("Press to record a new shortcut. Esc cancels.", "按下后录制新快捷键，Esc 取消。"))
        }
    }

    private func beginRecording(_ target: Target) {
        stopMonitor()
        recordingTarget = target
        // Otherwise pressing a combination that is already bound fires it.
        services.pauseHotKeys(true)
        shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }
            guard let recordingTarget, let shortcut = KeyboardShortcutConfig(event: event) else {
                return event
            }
            switch recordingTarget {
            case .text:
                draft.textHotKey = shortcut
            case .screenshot:
                draft.screenshotHotKey = shortcut
            }
            stopRecording()
            save()
            return nil
        }
    }

    private func stopRecording() {
        recordingTarget = nil
        stopMonitor()
    }

    private func stopMonitor() {
        services.pauseHotKeys(false)
        if let shortcutMonitor {
            NSEvent.removeMonitor(shortcutMonitor)
            self.shortcutMonitor = nil
        }
    }

    // MARK: - Permission polling

    private func refreshPermissionStatus() {
        accessibilityTrusted = PermissionChecker.isAccessibilityTrusted
        screenRecordingTrusted = PermissionChecker.isScreenRecordingTrusted
        secureInputActive = IsSecureEventInputEnabled()
    }

    private func startPermissionPolling() {
        permissionPollTask?.cancel()
        permissionPollTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                refreshPermissionStatus()
            }
        }
    }
}
