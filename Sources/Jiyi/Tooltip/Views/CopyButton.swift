// Modified by Targo contributors.
import AppKit
import SwiftUI

/// Per-row copy button with a short "copied" checkmark. Owns its feedback
/// state so every row doesn't re-implement the timer.
struct CopyButton: View {
    let text: String
    var tooltip: String = L.pick("Copy this", "复制这一条")
    /// Result rows keep the icon hidden until the pointer is over the row, so
    /// a stack of translations reads as text, not as a column of buttons.
    /// VoiceOver still finds it; the copied checkmark always shows.
    var isVisible: Bool = true
    var accessibilityID = "tooltip.copy"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            guard !text.isEmpty else { return }
            Self.copy(text)
            resetTask?.cancel()
            copied = true
            resetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                if !Task.isCancelled { copied = false }
            }
        } label: {
            ResultGlyph(
                systemName: copied ? "checkmark" : "square.on.square",
                tint: copied ? .green : nil
            )
            .opacity(isVisible || copied ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isVisible)
        }
        .buttonStyle(TooltipIconButtonStyle())
        .help(copied ? L.pick("Copied", "已复制") : tooltip)
        .accessibilityLabel(copied ? L.pick("Copied", "已复制") : tooltip)
        .accessibilityIdentifier(accessibilityID)
    }

    /// Also the result rows' Copy accessibility action.
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
