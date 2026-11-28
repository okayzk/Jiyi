// Modified by Targo contributors.
import SwiftUI

extension TranslationResultView {
    /// Changes only when a result changes phase (loading, streaming, done,
    /// failed) or rows come and go, not on every streamed token, so the
    /// chrome animates arrivals without re-animating each new word.
    var transitionKey: [Int] {
        func phase(_ state: SegmentState) -> Int {
            switch state {
            case .loading: return 0
            case .streaming: return 1
            case .success: return 2
            case .failure: return 3
            }
        }
        switch viewModel.state {
        case .text(let segments):
            let dictionary: Int
            switch segments.dictionary?.state {
            case .none: dictionary = 0
            case .loading: dictionary = 1
            case .success: dictionary = 2
            case .notFound: dictionary = 3
            }
            let rows = segments.allSegments.map { segment in
                phase(segment.state) * 10 + (TranslationProviderID.allCases.firstIndex(of: segment.id) ?? 0)
            }
            return [1, dictionary] + rows
        case .input: return [2]
        case .screenshotLoading: return [3]
        case .screenshotStreaming: return [4]
        case .screenshotSuccess: return [5]
        case .failure: return [6]
        case .idle: return [0]
        }
    }

    /// The window's answer once it has landed, for VoiceOver: the dictionary
    /// entry, else the main result (or its error when every service failed),
    /// or the screenshot's result. Nil while it is still coming.
    var announcement: String? {
        switch viewModel.state {
        case .text(let segments):
            switch segments.dictionary?.state {
            case .loading: return nil
            case .success(let entry): return TooltipAnnouncement.text(for: entry)
            case .notFound(let source): return L.pick("No entry in \(source.displayName)", "\(source.displayName)里没有这个词")
            case .none: break
            }
            guard let primary = primarySegment(in: orderedSegments(segments)) else { return nil }
            switch primary.state {
            case .success(let output, _, _, _):
                return "\(title(for: primary)): \(output.result)"
            case .failure(let error):
                return "\(title(for: primary)): \(error.title)"
            case .loading, .streaming:
                return nil
            }
        case .screenshotSuccess(let output, _, _):
            return output.items.joined(separator: "\n")
        case .failure(let error):
            return error.title
        case .idle, .input, .screenshotLoading, .screenshotStreaming:
            return nil
        }
    }
}
