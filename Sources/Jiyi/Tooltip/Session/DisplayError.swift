// Modified by Targo contributors.
import Foundation

struct DisplayError: Equatable {
    var title: String
    var message: String?

    init(_ error: Error) {
        let fallback = L.pick("Something went wrong", "出错了")
        if let localizedError = error as? LocalizedError {
            title = localizedError.errorDescription ?? fallback
            message = localizedError.recoverySuggestion
        } else {
            title = fallback
            message = error.localizedDescription
        }
    }
}
