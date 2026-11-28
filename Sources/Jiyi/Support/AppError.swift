// Modified by Targo contributors.
import Foundation

enum AppError: LocalizedError {
    case accessibilityPermissionRequired
    case noSelectedText
    case invalidAIBaseURL(String)
    case noTextModelConfigured
    case aiRequestFailed(String)
    case aiUnavailable(String)
    /// Built-in HTTP translators (Google / Microsoft). `name` is the
    /// provider's display name so the row copy never says "AI" for them.
    case providerRequestFailed(name: String, detail: String)
    case providerUnavailable(name: String, detail: String)
    /// On-device Apple translation can't run for this pair — typically the
    /// language pack isn't downloaded or the pair isn't supported.
    case systemTranslationUnavailable(String)
    case emptyTranslation
    case noScreenshotText
    case screenRecordingPermissionRequired
    case screenshotCancelled
    case screenshotFailed(String)

    var errorDescription: String? {
        switch self {
        case .accessibilityPermissionRequired:
            return L.pick("Accessibility permission required", "需要辅助功能权限")
        case .noSelectedText:
            return L.pick("No selected text", "没有取到选中的文本")
        case .invalidAIBaseURL(let url):
            return L.pick("Invalid AI Base URL: \(url)", "AI Base URL 无效：\(url)")
        case .noTextModelConfigured:
            return L.pick("Translation model not configured", "还没有配置划词翻译模型")
        case .aiUnavailable:
            return L.pick("Can't reach AI service", "AI 服务无法连接")
        case .aiRequestFailed:
            return L.pick("AI request failed", "AI 请求失败")
        case .providerUnavailable(let name, _):
            return L.pick("Can't reach \(name)", "\(name) 无法连接")
        case .providerRequestFailed(let name, _):
            return L.pick("\(name) request failed", "\(name) 请求失败")
        case .systemTranslationUnavailable:
            return L.pick("System translation unavailable", "系统翻译不可用")
        case .emptyTranslation:
            return L.pick("Model returned no translation", "模型没有返回翻译结果")
        case .noScreenshotText:
            return L.pick("No readable text found in screenshot", "截图里没有识别到文字")
        case .screenRecordingPermissionRequired:
            return L.pick("Screen recording permission required", "需要屏幕录制权限")
        case .screenshotCancelled:
            return L.pick("Screenshot cancelled", "已取消截图")
        case .screenshotFailed:
            return L.pick("Screenshot failed", "截图失败")
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .accessibilityPermissionRequired:
            return L.pick(
                "Allow \(Branding.englishName) under System Settings → Privacy & Security → Accessibility, then try again.",
                "请在系统设置 → 隐私与安全性 → 辅助功能中允许\(Branding.chineseName)，然后再试一次。"
            )
        case .noSelectedText:
            return L.pick(
                "Select some copyable text first, then press the hotkey.",
                "请先在当前应用里选中一段可复制的文本，再按快捷键。"
            )
        case .invalidAIBaseURL:
            return L.pick(
                "Check the Base URL in Settings. \(Branding.englishName) uses OpenAI-compatible Chat Completions.",
                "请在设置中检查 Base URL。当前版本使用 OpenAI-compatible Chat Completions。"
            )
        case .noTextModelConfigured:
            return L.pick(
                "Open Settings and fill in the Translation Model field.",
                "请打开设置，填写『翻译模型』。"
            )
        case .aiUnavailable(let detail):
            return L.pick(
                "Make sure the Base URL is reachable; check the API key if needed. Detail: \(detail)",
                "请确认 Base URL 可访问，必要时检查 API Key。详情：\(detail)"
            )
        case .aiRequestFailed(let detail):
            return detail
        case .providerUnavailable(_, let detail), .providerRequestFailed(_, let detail):
            return detail
        case .systemTranslationUnavailable(let detail):
            return detail
        case .emptyTranslation:
            return L.pick(
                "Try a different model, or shorten the input and retry.",
                "可以换一个模型，或缩短要翻译的文本后重试。"
            )
        case .noScreenshotText:
            return L.pick(
                "Open /tmp/\(Branding.namespace)-last-screenshot.png to inspect the capture, or add its language under Settings → Advanced → Recognition Languages.",
                "可打开 /tmp/\(Branding.namespace)-last-screenshot.png 查看截图，或在 设置 → 高级 → 识别语言 中加入它的语言。"
            )
        case .screenRecordingPermissionRequired:
            return L.pick(
                "Allow \(Branding.englishName) under System Settings → Privacy & Security → Screen Recording, then try screenshot translation again.",
                "请在系统设置 → 隐私与安全性 → 屏幕录制中允许\(Branding.chineseName)，然后重新尝试截图翻译。"
            )
        case .screenshotCancelled:
            return nil
        case .screenshotFailed(let detail):
            return detail
        }
    }
}
