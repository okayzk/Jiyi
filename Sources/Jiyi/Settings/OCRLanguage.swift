// Modified by Targo contributors.
import Foundation

/// A language Vision can recognise, as Settings offers it. Curated to the
/// ones Targo users are likely to need; the order is the add-language menu's.
/// The chosen codes live in `AppConfiguration.ocrLanguages`.
struct OCRLanguage: Identifiable, Equatable {
    let code: String
    let english: String
    let chinese: String
    var id: String { code }
    var displayName: String { L.pick(english, chinese) }

    static let all: [OCRLanguage] = [
        .init(code: "zh-Hans", english: "Chinese (Simplified)", chinese: "中文（简）"),
        .init(code: "zh-Hant", english: "Chinese (Traditional)", chinese: "中文（繁）"),
        .init(code: "en-US",   english: "English", chinese: "英文"),
        .init(code: "ja-JP",   english: "Japanese", chinese: "日文"),
        .init(code: "ko-KR",   english: "Korean", chinese: "韩文"),
        .init(code: "fr-FR",   english: "French", chinese: "法文"),
        .init(code: "de-DE",   english: "German", chinese: "德文"),
        .init(code: "es-ES",   english: "Spanish", chinese: "西班牙文"),
        .init(code: "it-IT",   english: "Italian", chinese: "意大利文"),
        .init(code: "pt-BR",   english: "Portuguese", chinese: "葡萄牙文"),
        .init(code: "ru-RU",   english: "Russian", chinese: "俄文"),
        .init(code: "uk-UA",   english: "Ukrainian", chinese: "乌克兰文")
    ]
}
