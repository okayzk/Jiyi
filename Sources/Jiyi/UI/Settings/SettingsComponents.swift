import AppKit
import SwiftUI

/// Shared metrics for every settings pane. The window follows the system
/// settings form: equally wide panes, groups of rows on a rounded backing,
/// the name on the left and the control on the right.
enum SettingsStyle {
    static let paneWidth: CGFloat = 480
    /// Taller panes scroll inside the window instead of growing past this.
    static let maxPaneHeight: CGFloat = 640
    static let pagePadding: CGFloat = 20
    static let groupSpacing: CGFloat = 16
    static let groupCornerRadius: CGFloat = 10
    static let groupInset: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 8
    static let rowMinHeight: CGFloat = 38
    static let disabledOpacity: Double = 0.45
    static let textFieldWidth: CGFloat = 250
    /// Menu pickers share one width. Hugging their title broke when a pane
    /// was laid out before its menu existed, leaving a one-letter popup.
    static let pickerWidth: CGFloat = 170
    static let numberFieldWidth: CGFloat = 80

    static let sectionTitleFont = Font.system(size: 13, weight: .semibold)
    static let rowTitleFont = Font.system(size: 13)
    static let rowSubtitleFont = Font.system(size: 11)
    static let bodyFont = Font.system(size: 11)

    /// Kept at zero for rows inside a group: the group already insets its
    /// rows, so a row never pads itself horizontally.
    static let rowHorizontalPadding: CGFloat = 0
}

/// One settings pane: a column of groups that takes its natural height and
/// only scrolls once it would be taller than `SettingsStyle.maxPaneHeight`.
/// The measured height becomes the hosting controller's preferred size, which
/// the tab controller turns into the window height.
struct SettingsPage<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsStyle.groupSpacing) {
                content()
            }
            .padding(SettingsStyle.pagePadding)
            .frame(width: SettingsStyle.paneWidth, alignment: .leading)
            .readHeight { contentHeight = $0 }
        }
        .scrollIndicators(contentHeight > SettingsStyle.maxPaneHeight ? .automatic : .never)
        .frame(
            width: SettingsStyle.paneWidth,
            height: min(max(contentHeight, 1), SettingsStyle.maxPaneHeight)
        )
    }
}

/// Rows on one rounded backing. The title, when a group needs one to be
/// understood, sits above the backing; the footer explains the group below it.
struct SettingsSection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(SettingsStyle.sectionTitleFont)
                    .foregroundStyle(.secondary)
                    .padding(.leading, SettingsStyle.groupInset)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, SettingsStyle.groupInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SettingsStyle.groupCornerRadius, style: .continuous)
                    .fill(Color(nsColor: .quaternarySystemFill))
            )
            if let footer {
                Text(footer)
                    .font(SettingsStyle.rowSubtitleFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsStyle.groupInset)
            }
        }
    }
}

/// Standard row: title (and an optional line of explanation) on the left,
/// the control on the right. `id` becomes the control's accessibility
/// identifier, so scripts and assistive apps find it in either language.
struct SettingsRow<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var id: String? = nil
    var dimmed: Bool = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SettingsStyle.rowTitleFont)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(SettingsStyle.rowSubtitleFont)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
                .accessibilityID(id)
        }
        .padding(.vertical, SettingsStyle.rowVerticalPadding)
        .frame(minHeight: SettingsStyle.rowMinHeight)
        .opacity(dimmed ? SettingsStyle.disabledOpacity : 1)
        .disabled(dimmed)
    }
}

/// Hairline between two rows of a group.
struct SettingsRowDivider: View {
    var body: some View {
        Divider()
    }
}

/// Switch row. The title doubles as the switch's accessibility label, so
/// VoiceOver reads the setting's name rather than an unnamed switch.
struct SettingsToggleRow: View {
    let title: String
    var subtitle: String = ""
    var id: String? = nil
    @Binding var isOn: Bool
    var onChange: () -> Void = {}

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle.isEmpty ? nil : subtitle, id: id) {
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .onChange(of: isOn) {
                    onChange()
                }
        }
    }
}

/// Text field row, the field on the right like every other control.
struct SettingsTextRow: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var id: String? = nil
    var onChange: () -> Void = {}

    var body: some View {
        SettingsRow(title: title, id: id) {
            TextField(title, text: $text, prompt: Text(placeholder))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(width: SettingsStyle.textFieldWidth)
                .onChange(of: text) { onChange() }
        }
    }
}

/// SecureField variant of `SettingsTextRow`.
struct SettingsSecureRow: View {
    let title: String
    @Binding var text: String
    let placeholder: String
    var id: String? = nil
    var onChange: () -> Void = {}

    var body: some View {
        SettingsRow(title: title, id: id) {
            SecureField(title, text: $text, prompt: Text(placeholder))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(width: SettingsStyle.textFieldWidth)
                .onChange(of: text) { onChange() }
        }
    }
}

/// Note under a group (`.info`) or a highlighted warning (`.warning`).
struct SettingsNotice: View {
    enum Style {
        case info
        case warning
    }

    let text: String
    var title: String? = nil
    var style: Style = .info

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: style == .warning ? "exclamationmark.triangle.fill" : "info.circle")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(style == .warning ? Color.orange : Color.secondary)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                if let title {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                Text(text)
                    .font(SettingsStyle.bodyFont)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsStyle.groupInset)
        .padding(.vertical, style == .warning ? 10 : 0)
        .background {
            if style == .warning {
                RoundedRectangle(cornerRadius: SettingsStyle.groupCornerRadius, style: .continuous)
                    .fill(Color.orange.opacity(0.10))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Small reachability dot used next to service names and Test buttons.
/// Green = reachable, red = unavailable, orange = probing, gray = not
/// checked yet.
struct ProviderHealthIndicator: View {
    let health: ProviderHealth
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .help(helpText)
            .accessibilityElement()
            .accessibilityLabel(Text(L.pick("Status", "状态")))
            .accessibilityValue(Text(helpText))
    }

    private var color: Color {
        switch health {
        case .unknown: return Color.secondary.opacity(0.35)
        case .checking: return .orange
        case .reachable: return .green
        case .unreachable: return .red
        }
    }

    private var helpText: String {
        switch health {
        case .unknown:
            return L.pick("Not checked yet", "尚未检测")
        case .checking:
            return L.pick("Checking…", "检测中…")
        case .reachable:
            return L.pick("Reachable", "可达")
        case .unreachable(let detail):
            return "\(L.pick("Unreachable", "不可达")): \(detail)"
        }
    }
}

/// Permission status row (Accessibility / Screen Recording). Granted shows
/// a check; missing offers the System Settings pane. Status is polled by
/// the page, so there is no manual refresh.
struct SettingsPermissionRow: View {
    let title: String
    let requirement: String
    let granted: Bool
    var id: String? = nil
    var openSettings: () -> Void

    var body: some View {
        SettingsRow(title: title, subtitle: requirement, id: id) {
            if granted {
                Label(L.pick("Granted", "已授权"), systemImage: "checkmark.circle.fill")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.multicolor)
            } else {
                Button(L.pick("Open System Settings", "打开系统设置"), action: openSettings)
            }
        }
    }
}

extension View {
    /// Stable identifier for scripts and assistive apps; nil leaves the view
    /// untouched instead of giving it an empty identifier.
    @ViewBuilder
    func accessibilityID(_ id: String?) -> some View {
        if let id {
            accessibilityIdentifier(id)
        } else {
            self
        }
    }
}
