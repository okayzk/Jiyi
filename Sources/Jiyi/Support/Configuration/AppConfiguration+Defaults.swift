// Modified by Targo contributors.
import Foundation

extension AppConfiguration {
    static let tooltipTextSizeRange: ClosedRange<Double> = 13...18
    static let defaultTooltipTextSize: Double = 15

    static let defaultAPIProviders: [APIProviderEntry] = [
        .init(kind: .google, enabled: true),
        .init(kind: .microsoft, enabled: true),
        .init(kind: .deepl, enabled: true),
        .init(kind: .system, enabled: true)
    ]

    /// Every built-in service is a default until the user narrows the set.
    /// Keeping the IDs (rather than only the currently-enabled ones) means a
    /// provider enabled later joins the defaults without needing a migration.
    static let defaultProviderIDs: [String] = [
        TranslationProviderID.google,
        .microsoft,
        .deepl,
        .system,
        .ai
    ].map(\.rawValue)

    /// Default screenshot OCR languages — Simplified Chinese, English,
    /// Japanese. Covers the bulk of typical user input; settings lets the
    /// user add/remove from the full curated list.
    /// API providers in their default order, then AI.
    static let defaultServiceOrder: [String] = defaultAPIProviders.map(\.id) + [TranslationProviderID.ai.rawValue]

    static let defaultOCRLanguages: [String] = ["zh-Hans", "en-US", "ja-JP"]

    static let defaultConfig = AppConfiguration(
        // AI is off by default — it requires the user to configure base URL /
        // key / model. API translation works out of the box with the
        // built-in Google + Microsoft adapters, so we ship it on.
        aiEnabled: false,
        apiProviders: defaultAPIProviders,
        apiFallbackEnabled: false,
        baseURL: "http://localhost:11434/v1",
        apiKey: "",
        textModel: "",
        screenshotModel: "",
        targetLanguage: L.isChinese ? "简体中文" : "English",
        secondaryTargetLanguage: L.isChinese ? "English" : "简体中文",
        systemPrompt: defaultSystemPrompt,
        smartExplanationPrompt: defaultSmartExplanationPrompt,
        // 10s default — long enough for typical word/sentence translations
        // even on a slow LLM, short enough that users notice quickly when
        // the endpoint is unreachable.
        timeoutSeconds: 10,
        phoneticEnabled: false,
        smartExplanationEnabled: false,
        smartExplanationExpandedByDefault: false,
        appearanceMode: .auto,
        uiLanguage: .auto,
        cacheEnabled: true,
        cacheTTLDays: 90,
        cacheMaxEntries: 2000,
        textHotKey: .defaultText,
        screenshotHotKey: .defaultScreenshot,
        screenshotUseVisionOCR: true,
        ocrLanguages: defaultOCRLanguages,
        pinnedNoteFollowsAcrossSpaces: false,
        launchAtLogin: false,
        hideMenuBarIcon: false,
        tooltipTextSize: defaultTooltipTextSize,
        alwaysShowSource: false,
        foldsOtherResults: false,
        dictionaryEnabled: true,
        dictionarySkipsTranslation: true,
        dictionaryMaxWords: 4,
        dictionarySources: DictionarySourceSetting.defaults
    )
}
