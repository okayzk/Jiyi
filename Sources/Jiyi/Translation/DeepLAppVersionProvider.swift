import Foundation

/// Resolves the DeepL iOS marketing version advertised in the oneshot
/// request. DeepL rate-limits clients whose `User-Agent` + `app_information`
/// version is stale, so the value is refreshed from the public iTunes lookup
/// API at most once per day. A failed lookup is retried after 15 minutes and
/// otherwise falls back to the last known / pinned version.
actor DeepLAppVersionProvider {
    static let shared = DeepLAppVersionProvider()

    private static let fallbackVersion = "26.56"
    private static let lookupURL = URL(string: "https://itunes.apple.com/lookup?id=1552407475&country=us")!
    private static let cacheLifetime: TimeInterval = 24 * 60 * 60
    private static let retryDelay: TimeInterval = 15 * 60
    private static let lookupTimeout: TimeInterval = 3

    private var cachedVersion: String?
    private var fetchedAt: Date?
    private var lastAttemptAt: Date?
    private var lookupTask: Task<String?, Never>?

    func currentVersion() async -> String {
        let now = Date()

        if let cachedVersion,
           let fetchedAt,
           now.timeIntervalSince(fetchedAt) < Self.cacheLifetime {
            return cachedVersion
        }

        if let lookupTask {
            return await resolve(lookupTask)
        }

        if let lastAttemptAt,
           now.timeIntervalSince(lastAttemptAt) < Self.retryDelay {
            return cachedVersion ?? Self.fallbackVersion
        }

        lastAttemptAt = now
        let task = Task { await Self.fetchLatestVersion() }
        lookupTask = task
        return await resolve(task)
    }

    private func resolve(_ task: Task<String?, Never>) async -> String {
        let version = await task.value
        lookupTask = nil
        guard let version else {
            return cachedVersion ?? Self.fallbackVersion
        }
        cachedVersion = version
        fetchedAt = Date()
        return version
    }

    private static func fetchLatestVersion() async -> String? {
        var request = URLRequest(url: lookupURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = lookupTimeout

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                return nil
            }
            return parseVersion(from: data)
        } catch {
            return nil
        }
    }

    private static func parseVersion(from data: Data) -> String? {
        struct LookupResponse: Decodable {
            struct App: Decodable {
                let trackId: Int
                let bundleId: String
                let artistName: String
                let version: String
            }

            let resultCount: Int
            let results: [App]
        }

        guard let lookup = try? JSONDecoder().decode(LookupResponse.self, from: data),
              lookup.resultCount == 1,
              let app = lookup.results.first,
              app.trackId == 1_552_407_475,
              app.bundleId == "com.linguee.DeepLMobileTranslator",
              app.artistName == "DeepL SE",
              isValidVersion(app.version) else {
            return nil
        }
        return app.version
    }

    private static func isValidVersion(_ version: String) -> Bool {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        return (2...4).contains(parts.count) && parts.allSatisfy { part in
            !part.isEmpty && part.unicodeScalars.allSatisfy { (48...57).contains($0.value) }
        }
    }
}
