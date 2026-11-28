// Modified by Targo contributors.
import SwiftUI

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
