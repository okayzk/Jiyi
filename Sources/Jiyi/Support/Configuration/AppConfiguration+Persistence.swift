// Modified by Targo contributors.
import Foundation

extension AppConfiguration {
    static func load() -> AppConfiguration {
        var config = loadSavedConfig() ?? defaultConfig

        let environment = ProcessInfo.processInfo.environment
        if let value = environment["\(Branding.environmentPrefix)_AI_BASE_URL"], !value.isEmpty {
            config.baseURL = value
        }
        if let value = environment["\(Branding.environmentPrefix)_API_KEY"], !value.isEmpty {
            config.apiKey = value
        }
        if let value = environment["\(Branding.environmentPrefix)_TEXT_MODEL"], !value.isEmpty {
            config.textModel = value
        }
        if let value = environment["\(Branding.environmentPrefix)_SCREENSHOT_MODEL"], !value.isEmpty {
            config.screenshotModel = value
        }
        if let value = environment["\(Branding.environmentPrefix)_TARGET_LANGUAGE"], !value.isEmpty {
            config.targetLanguage = value
        }

        return config
    }

    private static func loadSavedConfig() -> AppConfiguration? {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return nil
        }
        return try? JSONDecoder().decode(AppConfiguration.self, from: data)
    }
}
