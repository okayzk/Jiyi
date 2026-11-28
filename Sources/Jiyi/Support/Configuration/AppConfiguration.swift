// Modified by Targo contributors.
import Foundation

struct AppConfiguration: Codable, Equatable {
    // MARK: - Translation mode
    /// Whether the AI service is on (either automatic or on demand).
    var aiEnabled: Bool
    /// Built-in API providers and whether each is on. Their order is not
    /// used: `serviceOrder` orders every service, AI included.
    var apiProviders: [APIProviderEntry]
    /// Every service ID (API providers and AI) in the order results appear
    /// in the tooltip. The first available one is the main result.
    var serviceOrder: [String]
    /// When on, an API provider that fails mid-translation triggers a
    /// fallback: every other enabled API provider not already on screen is
    /// added to the same translation. The failed row stays visible as an
    /// unreachable result. Off by default.
    var apiFallbackEnabled: Bool
    /// Providers called on every new translation. This is a subset of the
    /// services that are available (top-level toggles + per-provider
    /// enablement); any other enabled service can still be swapped into a
    /// single result from its header. If nothing here matches an available
    /// service, all available services are used so a translation never
    /// silently produces zero rows.
    var defaultProviderIDs: [String]
    /// Show a dictionary card for eligible single words / fixed phrases,
    /// from the sources in `dictionarySources`. On by default so the
    /// feature works without setup — the settings page documents the
    /// network/privacy trade-off.
    var dictionaryEnabled: Bool
    /// When on, a successful dictionary lookup replaces the normal API/AI
    /// rows for eligible words/phrases: translation providers are not called.
    /// If the dictionary misses, translation runs as usual. On by default.
    var dictionarySkipsTranslation: Bool
    /// Maximum number of whitespace-separated words that still count as a
    /// dictionary lookup (1...4). Longer input is translated normally only.
    var dictionaryMaxWords: Int
    /// Every dictionary source once, in lookup order, with its mode.
    var dictionarySources: [DictionarySourceSetting]

    // MARK: - AI provider config
    var baseURL: String
    var apiKey: String
    var textModel: String
    /// Decides how `textModel` is prompted and parsed; see `AIModelKind`.
    var aiModelKind: AIModelKind
    var screenshotModel: String
    var targetLanguage: String
    /// Used instead of `targetLanguage` when the source is already in the
    /// target language (Chinese ⇄ English for most users). Empty disables
    /// the swap.
    var secondaryTargetLanguage: String
    var systemPrompt: String
    var smartExplanationPrompt: String
    var timeoutSeconds: Double
    var phoneticEnabled: Bool
    var smartExplanationEnabled: Bool
    var smartExplanationExpandedByDefault: Bool

    // MARK: - Screenshot
    /// When on (default), screenshot translation runs macOS Vision OCR
    /// first to extract text, then feeds the text through the regular
    /// multi-provider pipeline (API rows + AI segment). When off, the
    /// screenshot bytes are sent directly to the configured AI vision
    /// model. We auto-fall-back to AI vision when OCR finds no text.
    var screenshotUseVisionOCR: Bool
    /// BCP-47 codes Vision should try when recognising. Order matters —
    /// Vision prefers earlier entries on ambiguity. Defaults to
    /// Simplified Chinese + English + Japanese.
    var ocrLanguages: [String]

    // MARK: - Cross-cutting
    var appearanceMode: AppearanceMode
    /// UI language preference. `.auto` follows the system locale (zh-* →
    /// Chinese, else English); the other cases hard-override.
    var uiLanguage: UILanguage
    var cacheEnabled: Bool
    var cacheTTLDays: Int
    var cacheMaxEntries: Int
    var textHotKey: KeyboardShortcutConfig
    var screenshotHotKey: KeyboardShortcutConfig
    /// When on, pinned notes survive Spaces / desktop switches by joining
    /// every Space (`.canJoinAllSpaces`). Default off because most users
    /// pin a note in the context of one desktop and expect it to stay
    /// there. Opt-in for the "follow me everywhere" workflow.
    var pinnedNoteFollowsAcrossSpaces: Bool
    /// Registers the app as a login item via `SMAppService`. Only takes
    /// effect from a bundled .app — `swift run` builds log and skip.
    var launchAtLogin: Bool
    /// Hides the menu bar status item. Settings stay reachable from the
    /// translation window header and by launching the app again while it
    /// is already running.
    var hideMenuBarIcon: Bool
    /// Base point size of the translation text in the tooltip and pinned
    /// notes. Every other tooltip font is derived from it (see
    /// `TooltipTypography`), so one value scales the whole window.
    var tooltipTextSize: Double
    /// When on, the source text starts expanded under the language pair.
    /// Off by default: the selection is usually still visible on screen.
    var alwaysShowSource: Bool
    /// Whether each translation starts with the other results folded into
    /// one "N more results" line. The fold itself is always available.
    var foldsOtherResults: Bool

    static let storageKey = "\(Branding.namespace).configuration.v1"

    init(
        aiEnabled: Bool = false,
        apiProviders: [APIProviderEntry] = AppConfiguration.defaultAPIProviders,
        serviceOrder: [String] = AppConfiguration.defaultServiceOrder,
        apiFallbackEnabled: Bool = false,
        baseURL: String,
        apiKey: String,
        textModel: String,
        aiModelKind: AIModelKind = .general,
        screenshotModel: String,
        targetLanguage: String,
        secondaryTargetLanguage: String = "",
        systemPrompt: String,
        smartExplanationPrompt: String,
        timeoutSeconds: Double,
        phoneticEnabled: Bool = false,
        smartExplanationEnabled: Bool = false,
        smartExplanationExpandedByDefault: Bool = false,
        appearanceMode: AppearanceMode = .auto,
        uiLanguage: UILanguage = .auto,
        cacheEnabled: Bool = true,
        cacheTTLDays: Int = 90,
        cacheMaxEntries: Int = 2000,
        textHotKey: KeyboardShortcutConfig = .defaultText,
        screenshotHotKey: KeyboardShortcutConfig = .defaultScreenshot,
        screenshotUseVisionOCR: Bool = true,
        ocrLanguages: [String] = AppConfiguration.defaultOCRLanguages,
        pinnedNoteFollowsAcrossSpaces: Bool = false,
        launchAtLogin: Bool = false,
        hideMenuBarIcon: Bool = false,
        tooltipTextSize: Double = AppConfiguration.defaultTooltipTextSize,
        alwaysShowSource: Bool = false,
        foldsOtherResults: Bool = false,
        defaultProviderIDs: [String] = AppConfiguration.defaultProviderIDs,
        dictionaryEnabled: Bool = true,
        dictionarySkipsTranslation: Bool = true,
        dictionaryMaxWords: Int = 4,
        dictionarySources: [DictionarySourceSetting] = DictionarySourceSetting.defaults
    ) {
        self.aiEnabled = aiEnabled
        self.apiProviders = apiProviders
        self.serviceOrder = serviceOrder
        self.apiFallbackEnabled = apiFallbackEnabled
        self.defaultProviderIDs = defaultProviderIDs
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.textModel = textModel
        self.aiModelKind = aiModelKind
        self.screenshotModel = screenshotModel
        self.targetLanguage = targetLanguage
        self.secondaryTargetLanguage = secondaryTargetLanguage
        self.systemPrompt = systemPrompt
        self.smartExplanationPrompt = smartExplanationPrompt
        self.timeoutSeconds = timeoutSeconds
        self.phoneticEnabled = phoneticEnabled
        self.smartExplanationEnabled = smartExplanationEnabled
        self.smartExplanationExpandedByDefault = smartExplanationExpandedByDefault
        self.appearanceMode = appearanceMode
        self.uiLanguage = uiLanguage
        self.cacheEnabled = cacheEnabled
        self.cacheTTLDays = cacheTTLDays
        self.cacheMaxEntries = cacheMaxEntries
        self.textHotKey = textHotKey
        self.screenshotHotKey = screenshotHotKey
        self.screenshotUseVisionOCR = screenshotUseVisionOCR
        self.ocrLanguages = ocrLanguages
        self.pinnedNoteFollowsAcrossSpaces = pinnedNoteFollowsAcrossSpaces
        self.launchAtLogin = launchAtLogin
        self.hideMenuBarIcon = hideMenuBarIcon
        self.tooltipTextSize = tooltipTextSize
        self.alwaysShowSource = alwaysShowSource
        self.foldsOtherResults = foldsOtherResults
        self.dictionaryEnabled = dictionaryEnabled
        self.dictionarySkipsTranslation = dictionarySkipsTranslation
        self.dictionaryMaxWords = min(4, max(1, dictionaryMaxWords))
        self.dictionarySources = DictionarySourceSetting.healed(dictionarySources)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppConfiguration.defaultConfig

        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        aiEnabled = try container.decodeIfPresent(Bool.self, forKey: .aiEnabled) ?? defaults.aiEnabled
        apiProviders = try container.decodeIfPresent([APIProviderEntry].self, forKey: .apiProviders)
            ?? defaults.apiProviders
        // The API master switch is gone: a configuration saved with it off
        // keeps every API provider off instead.
        if try legacy.decodeIfPresent(Bool.self, forKey: .apiEnabled) == false {
            for index in apiProviders.indices {
                apiProviders[index].enabled = false
            }
        }
        // Healing: make sure every known built-in provider has an entry.
        // Older persisted configs (or future ones missing a newly-added
        // built-in) get topped up with defaults rather than silently losing
        // an option.
        let knownIDs = Set(apiProviders.map(\.id))
        for fallback in defaults.apiProviders where !knownIDs.contains(fallback.id) {
            apiProviders.append(fallback)
        }
        if let order = try container.decodeIfPresent([String].self, forKey: .serviceOrder) {
            serviceOrder = order
        } else {
            // Before the unified order: API providers in their saved order,
            // AI first or last as "Show AI result first" said.
            let apiOrder = apiProviders.map(\.id)
            let aiFirst = try legacy.decodeIfPresent(Bool.self, forKey: .aiResultFirst) ?? false
            serviceOrder = aiFirst
                ? [TranslationProviderID.ai.rawValue] + apiOrder
                : apiOrder + [TranslationProviderID.ai.rawValue]
        }
        // Healing: every known service appears exactly once.
        var seen = Set<String>()
        serviceOrder = serviceOrder.filter { TranslationProviderID(rawValue: $0) != nil && seen.insert($0).inserted }
        for id in defaults.serviceOrder where !seen.contains(id) {
            serviceOrder.append(id)
        }
        defaultProviderIDs = try container.decodeIfPresent([String].self, forKey: .defaultProviderIDs)
            ?? defaults.defaultProviderIDs
        apiFallbackEnabled = try container.decodeIfPresent(Bool.self, forKey: .apiFallbackEnabled)
            ?? defaults.apiFallbackEnabled
        dictionaryEnabled = try container.decodeIfPresent(Bool.self, forKey: .dictionaryEnabled)
            ?? defaults.dictionaryEnabled
        dictionarySkipsTranslation = try container.decodeIfPresent(Bool.self, forKey: .dictionarySkipsTranslation)
            ?? defaults.dictionarySkipsTranslation
        dictionaryMaxWords = min(4, max(1, try container.decodeIfPresent(Int.self, forKey: .dictionaryMaxWords)
            ?? defaults.dictionaryMaxWords))
        // `try?`: a source this build doesn't know (saved by a newer one)
        // must not fail the whole configuration.
        dictionarySources = DictionarySourceSetting.healed(
            (try? container.decodeIfPresent([DictionarySourceSetting].self, forKey: .dictionarySources))
                ?? defaults.dictionarySources
        )

        baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL) ?? defaults.baseURL
        apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? defaults.apiKey
        textModel = try container.decodeIfPresent(String.self, forKey: .textModel) ?? defaults.textModel
        // `try?`: a kind this build doesn't know falls back instead of failing the configuration.
        aiModelKind = (try? container.decodeIfPresent(AIModelKind.self, forKey: .aiModelKind)) ?? defaults.aiModelKind
        screenshotModel = try container.decodeIfPresent(String.self, forKey: .screenshotModel) ?? defaults.screenshotModel
        targetLanguage = try container.decodeIfPresent(String.self, forKey: .targetLanguage) ?? defaults.targetLanguage
        secondaryTargetLanguage = try container.decodeIfPresent(String.self, forKey: .secondaryTargetLanguage) ?? defaults.secondaryTargetLanguage
        systemPrompt = try container.decodeIfPresent(String.self, forKey: .systemPrompt) ?? defaults.systemPrompt
        smartExplanationPrompt = try container.decodeIfPresent(String.self, forKey: .smartExplanationPrompt) ?? defaults.smartExplanationPrompt
        timeoutSeconds = try container.decodeIfPresent(Double.self, forKey: .timeoutSeconds) ?? defaults.timeoutSeconds
        phoneticEnabled = try container.decodeIfPresent(Bool.self, forKey: .phoneticEnabled) ?? defaults.phoneticEnabled
        smartExplanationEnabled = try container.decodeIfPresent(Bool.self, forKey: .smartExplanationEnabled) ?? defaults.smartExplanationEnabled
        smartExplanationExpandedByDefault = try container.decodeIfPresent(Bool.self, forKey: .smartExplanationExpandedByDefault) ?? defaults.smartExplanationExpandedByDefault
        appearanceMode = try container.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? defaults.appearanceMode
        uiLanguage = try container.decodeIfPresent(UILanguage.self, forKey: .uiLanguage) ?? defaults.uiLanguage
        cacheEnabled = try container.decodeIfPresent(Bool.self, forKey: .cacheEnabled) ?? defaults.cacheEnabled
        cacheTTLDays = try container.decodeIfPresent(Int.self, forKey: .cacheTTLDays) ?? defaults.cacheTTLDays
        cacheMaxEntries = try container.decodeIfPresent(Int.self, forKey: .cacheMaxEntries) ?? defaults.cacheMaxEntries
        textHotKey = try container.decodeIfPresent(KeyboardShortcutConfig.self, forKey: .textHotKey) ?? defaults.textHotKey
        screenshotHotKey = try container.decodeIfPresent(KeyboardShortcutConfig.self, forKey: .screenshotHotKey) ?? defaults.screenshotHotKey
        screenshotUseVisionOCR = try container.decodeIfPresent(Bool.self, forKey: .screenshotUseVisionOCR) ?? defaults.screenshotUseVisionOCR
        ocrLanguages = try container.decodeIfPresent([String].self, forKey: .ocrLanguages) ?? defaults.ocrLanguages
        if ocrLanguages.isEmpty {
            // Healing — if a user somehow saved an empty list, restore the
            // default so OCR still works without manual intervention.
            ocrLanguages = defaults.ocrLanguages
        }
        pinnedNoteFollowsAcrossSpaces = try container.decodeIfPresent(Bool.self, forKey: .pinnedNoteFollowsAcrossSpaces) ?? defaults.pinnedNoteFollowsAcrossSpaces
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
        hideMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .hideMenuBarIcon) ?? defaults.hideMenuBarIcon
        let textSize = try container.decodeIfPresent(Double.self, forKey: .tooltipTextSize) ?? defaults.tooltipTextSize
        tooltipTextSize = min(max(textSize, Self.tooltipTextSizeRange.lowerBound), Self.tooltipTextSizeRange.upperBound)
        alwaysShowSource = try container.decodeIfPresent(Bool.self, forKey: .alwaysShowSource) ?? defaults.alwaysShowSource
        foldsOtherResults = try container.decodeIfPresent(Bool.self, forKey: .foldsOtherResults) ?? defaults.foldsOtherResults
    }

    /// Keys of settings that were folded into others; read only to migrate.
    private enum LegacyKeys: String, CodingKey {
        case apiEnabled
        case aiResultFirst
    }

    var chatCompletionsURL: URL? {
        let trimmed = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if trimmed.hasSuffix("/chat/completions") {
            return URL(string: trimmed)
        }
        return URL(string: "\(trimmed)/chat/completions")
    }
}
