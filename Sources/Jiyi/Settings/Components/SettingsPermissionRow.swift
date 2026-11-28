// Modified by Targo contributors.
import SwiftUI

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
