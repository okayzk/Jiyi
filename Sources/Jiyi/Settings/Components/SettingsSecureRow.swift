// Modified by Targo contributors.
import SwiftUI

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
