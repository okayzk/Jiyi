// Modified by Targo contributors.
import SwiftUI

extension TranslationResultView {
    /// The original's box: the editor while editing (or typing fresh text),
    /// the read-only original when shown, nothing when folded.
    @ViewBuilder
    func sourceArea(sourceExpanded showSource: Bool, isVisible: Bool) -> some View {
        // Grows in place from its top edge; sliding in from above would sweep
        // it across the header.
        let transition: AnyTransition = .opacity.combined(with: .scale(scale: 0.97, anchor: .top))
        if isInput {
            inputBox(isVisible: isVisible)
                .transition(transition)
        } else if showSource, case .text(let segments) = viewModel.state, !segments.source.isEmpty {
            sourceBlock(segments)
                .transition(transition)
        }
    }

    /// The original under the header, in the same box as the editor. It
    /// becomes editable when clicked, in place: taking keyboard focus as soon
    /// as it shows would pull typing away from the app the user is in.
    private func sourceBlock(_ segments: TextSegments) -> some View {
        SourceBox {
            Text(segments.source)
                .font(typography.source)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, editorTextInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(L.pick("Original: \(segments.source)", "原文：\(segments.source)"))
                .accessibilityHint(L.pick("Opens the original for editing", "打开原文进行编辑"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onEditSource(segments.source, segments) }
                .accessibilityIdentifier("tooltip.source")
        } footer: {
            sourceHint(L.pick("Click to edit", "点击编辑"))
            SpeakButton(
                text: segments.source,
                id: "source|\(segments.source)",
                label: L.pick("Read Original Aloud", "朗读原文"),
                accessibilityID: "tooltip.source.speak"
            )
        }
        // The whole box opens the editor; the speak button keeps its click.
        .contentShape(Rectangle())
        .onTapGesture { onEditSource(segments.source, segments) }
    }

    private func sourceHint(_ text: String) -> some View {
        Text(text)
            .font(typography.caption)
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .accessibilityHidden(true)
    }

    // MARK: - Manual entry

    /// The editor, in the same box the original is shown in, with its submit
    /// button in the corner: Return translates, Shift-Return breaks the line.
    /// The hidden measuring copy gets plain text instead of a second editor,
    /// so focus can only ever land in the visible one.
    @ViewBuilder
    private func inputBox(isVisible: Bool) -> some View {
        let isEmpty = viewModel.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if !isVisible {
            SourceBox {
                Text(viewModel.inputDraft.isEmpty ? " " : viewModel.inputDraft)
                    .font(typography.source)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, editorTextInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                sourceHint(L.pick("Return to translate · Shift-Return for a new line", "回车翻译 · Shift+回车换行"))
                SourceBoxSymbol(systemName: "arrow.up.circle.fill")
            }
        } else {
            editorBox(isEmpty: isEmpty)
        }
    }

    private func editorBox(isEmpty: Bool) -> some View {
        SourceBox {
            TextEditor(text: $viewModel.inputDraft)
                .font(typography.source)
                .scrollContentBackground(.hidden)
                .focused($inputFocused)
                .frame(maxHeight: typography.scaled(160))
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .topLeading) {
                    if viewModel.inputDraft.isEmpty {
                        Text(L.pick("Type or paste text to translate", "输入或粘贴要翻译的文字"))
                            .font(typography.source)
                            .foregroundStyle(.tertiary)
                            .padding(.leading, editorTextInset)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(L.pick("Text to translate", "要翻译的文字"))
                .accessibilityHint(L.pick("Return translates, Shift-Return starts a new line", "回车翻译，Shift-回车换行"))
                .accessibilityIdentifier("tooltip.input")
                .onKeyPress(.return, phases: .down) { press in
                    if press.modifiers.contains(.shift) { return .ignored }
                    submitInput()
                    return .handled
                }
        } footer: {
            sourceHint(L.pick("Return to translate · Shift-Return for a new line", "回车翻译 · Shift+回车换行"))
            Button(action: submitInput) {
                SourceBoxSymbol(systemName: "arrow.up.circle.fill", isEnabled: !isEmpty)
            }
            .buttonStyle(.plain)
            .disabled(isEmpty)
            .help(L.pick("Translate (Return)", "翻译（回车）"))
            .accessibilityLabel(L.pick("Translate", "翻译"))
            .accessibilityIdentifier("tooltip.submit")
        }
        .onAppear {
            // Focus lands only once the panel is key; wait a turn for the
            // window to finish ordering front.
            DispatchQueue.main.async { inputFocused = true }
        }
    }

    private func submitInput() {
        let text = viewModel.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.inputDraft = ""
        onSubmitInput(text)
    }
}
