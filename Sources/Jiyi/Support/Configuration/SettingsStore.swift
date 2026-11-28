// Modified by Targo contributors.
import Combine
import Foundation

@MainActor
final class SettingsStore: ObservableObject {
    @Published private(set) var configuration: AppConfiguration
    @Published private(set) var lastSavedAt: Date?

    private static let lastSavedAtKey = "\(Branding.namespace).configuration.lastSavedAt"

    init(configuration: AppConfiguration = .load()) {
        self.configuration = configuration
        self.lastSavedAt = Self.loadLastSavedAt()
    }

    func save(_ configuration: AppConfiguration) throws {
        // Only an edited key touches the keychain, so a JIYI_API_KEY override
        // is never persisted by saving some other setting.
        if configuration.apiKey != self.configuration.apiKey {
            APIKeyStore.write(configuration.apiKey)
        }
        AppConfiguration.storeWithoutKey(configuration)
        self.configuration = configuration
        let now = Date()
        UserDefaults.standard.set(now, forKey: Self.lastSavedAtKey)
        lastSavedAt = now
    }

    private static func loadLastSavedAt() -> Date? {
        UserDefaults.standard.object(forKey: lastSavedAtKey) as? Date
    }
}
