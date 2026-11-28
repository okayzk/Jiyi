// Modified by Targo contributors.
import Foundation

struct ChatMessage: Encodable {
    var role: String
    var content: ChatContent

    static func text(role: String, content: String) -> ChatMessage {
        ChatMessage(role: role, content: .text(content))
    }

    static func parts(role: String, parts: [ChatContentPart]) -> ChatMessage {
        ChatMessage(role: role, content: .parts(parts))
    }
}
