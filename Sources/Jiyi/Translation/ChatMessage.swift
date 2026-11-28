// Modified by Targo contributors.
import Foundation

struct ChatMessage: Encodable {
    var role: String
    var content: String

    static func text(role: String, content: String) -> ChatMessage {
        ChatMessage(role: role, content: content)
    }
}
