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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            guard !text.isEmpty else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            resetTask?.cancel()
            copied = true
            resetTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                if !Task.isCancelled { copied = false }
            }
        } label: {
            ResultGlyph(
                systemName: copied ? "checkmark" : "doc.on.doc",
                tint: copied ? AnyShapeStyle(Color.green) : AnyShapeStyle(ResultIconStyle.tint)
            )
            .opacity(isVisible || copied ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: isVisible)
        }
        .buttonStyle(.borderless)
        .help(copied ? L.pick("Copied", "已复制") : tooltip)
        .accessibilityLabel(copied ? L.pick("Copied", "已复制") : tooltip)
    }
}
