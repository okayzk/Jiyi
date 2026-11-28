// Modified by Targo contributors.
import Foundation

/// Stable identifier for a translation provider. Doubles as a cache key
/// segment and a settings-persistence key.
enum TranslationProviderID: String, Codable, CaseIterable, Hashable {
    /// OpenAI-compatible Chat Completions endpoint (user-configured).
    case ai
    /// Built-in Google Translate adapter (unofficial public endpoint).
    case google
    /// Built-in Microsoft Translator adapter (unofficial edge endpoint).
    case microsoft
    /// Built-in DeepL adapter (unofficial iOS oneshot endpoint).
    case deepl
    /// macOS on-device translation (Apple Translation framework, 26+).
    case system
}

extension TranslationProviderID {
    var segmentKind: TranslationSegmentKind {
        switch self {
        case .ai: return .ai
        case .google, .microsoft, .deepl, .system: return .api
        }
    }

    /// Service name for settings and the per-result switch menu. Result
    /// headers keep using the provider's own `displayName` — the AI row
    /// shows its model there instead of the generic "AI".
    var displayName: String {
        switch self {
        case .ai: return "AI"
        case .google: return "Google"
        case .microsoft: return "Microsoft"
        case .deepl: return "DeepL"
        case .system: return "Apple"
        }
    }

    /// False for services that need a newer macOS than this build is
    /// running on. Such a service never runs and stays out of switch menus;
    /// Settings lists it dimmed with "Requires macOS 26".
    var isRuntimeAvailable: Bool {
        switch self {
        case .system:
            // Apple Translation needs macOS 26 (see SystemTranslationProvider).
            if #available(macOS 26.0, *) { return true }
            return false
        case .ai, .google, .microsoft, .deepl: return true
        }
    }
}
