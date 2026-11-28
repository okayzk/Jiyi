// Modified by Targo contributors.
import Foundation

extension TranslatorViewModel {
    /// Show the manual-entry editor. `prefill` and `previous` are used when
    /// the user clicks the source block of a finished manual translation:
    /// the editor opens with the original text and the previous result
    /// stays visible underneath. A fresh ⌥D input passes neither.
    func showInput(prefill: String = "", previous: TextSegments? = nil) {
        if previous == nil {
            cancelActiveTextTasks()
        }
        inputDraft = prefill
        inputPrevious = previous
        state = .input
    }

    /// Leave the editor opened from a result without translating: the result
    /// comes back as it is, including providers still streaming into it.
    func cancelSourceEditing() {
        guard case .input = state, let previous = inputPrevious else { return }
        // The result goes back first, so no frame shows an empty editor.
        state = .text(previous)
        inputPrevious = nil
        inputDraft = ""
    }

    /// Translate text this session already holds. The live tooltip goes
    /// through `AppDelegate`, which also owns the panel; pinned notes call
    /// this directly so their header refresh and manual editor use the same
    /// provider/cache pipeline.
    func translateText(_ text: String, bypassCache: Bool, preservesLineBreaks: Bool? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let keepsLines = preservesLineBreaks ?? state.preservesLineBreaks
        services.recordTranslation()
        beginTextTranslation(source: trimmed, preservesLineBreaks: keepsLines)
        let selection = SelectedText(text: trimmed, anchorRect: nil)
        Task { [weak self] in
            guard let self else { return }
            await self.translateSelection(selection, bypassCache: bypassCache, preservesLineBreaks: keepsLines)
        }
    }
}
