// Modified by Targo contributors.
import SwiftUI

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
