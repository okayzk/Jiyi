// Modified by Targo contributors.
import Foundation

extension AppConfiguration {
    static func load() -> AppConfiguration {
        var config = loadSavedConfig() ?? defaultConfig
        if config.apiKey.isEmpty {
            config.apiKey = APIKeyStore.read()
        } else if APIKeyStore.write(config.apiKey) {
            // Builds before the keychain kept the key in the preferences
            // file; once it is in the keychain, drop the plaintext copy.
            storeWithoutKey(config)
            AppLogger.log("api key moved from preferences to keychain")
        }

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

    /// Writes the configuration to preferences; the API key is left out
    /// because `APIKeyStore` keeps it.
    static func storeWithoutKey(_ config: AppConfiguration) {
        var stored = config
        stored.apiKey = ""
        guard let data = try? JSONEncoder().encode(stored) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
