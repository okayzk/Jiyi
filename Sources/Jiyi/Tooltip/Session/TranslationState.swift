// Modified by Targo contributors.
import Foundation

/// Top-level translation state — the single source of truth the tooltip and
/// pinned-note logic observe.
enum TranslationState: Equatable {
    case idle
    /// Manual-entry mode: the tooltip shows a text editor instead of
    /// results. Entered from ⌥D with nothing selected or from settings.
    case input
    /// Text translation in flight or complete. Carries the per-segment
    /// states (API rows + optional AI row). `bothDisabled == true` means
    /// the user has neither AI nor API enabled; the UI renders an empty
    /// state with a "Open settings" prompt.
    case text(TextSegments)
    case screenshotLoading(message: String, model: String, source: String)
    case screenshotStreaming(raw: String, output: TranslationOutput, model: String, source: String)
    case screenshotSuccess(output: TranslationOutput, source: String, model: String)
    case failure(DisplayError)
}
extension TranslationState {
    /// True only for a finished manual translation whose source can be
    /// reopened in the editor.
    var preservesLineBreaks: Bool {
        if case .text(let segments) = self { return segments.preservesLineBreaks }
        return false
    }

    var sourceText: String {
        switch self {
        case .text(let segments): return segments.source
        case .screenshotLoading(_, _, let source),
             .screenshotStreaming(_, _, _, let source),
             .screenshotSuccess(_, let source, _):
            return source
        case .idle, .input, .failure: return ""
        }
    }

    /// Convenience accessor for the live-tooltip auto-expand logic and the
    /// pin-as-note snapshot path. Returns the AI segment's output if it
    /// exists, falling back to the first successful API segment.
    var currentOutput: TranslationOutput {
        switch self {
        case .text(let segments):
            if let ai = segments.ai {
                let output = ai.state.output
                if !output.items.isEmpty { return output }
            }
            for segment in segments.api {
                let output = segment.state.output
                if !output.items.isEmpty { return output }
            }
            return .empty
        case .screenshotStreaming(_, let output, _, _),
             .screenshotSuccess(let output, _, _):
            return output
        case .idle, .input, .screenshotLoading, .failure:
            return .empty
        }
    }
}
