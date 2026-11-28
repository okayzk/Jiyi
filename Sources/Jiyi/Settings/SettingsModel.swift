// Modified by Targo contributors.
import AppKit
import Combine
import SwiftUI

/// The editable copy of the configuration shared by every settings pane.
/// Each pane edits `draft` and saves at once (switches, pickers) or after a
/// short pause (text fields); the store then publishes the saved value back.
@MainActor
final class SettingsModel: ObservableObject {
    @Published var draft: AppConfiguration

    private let store: SettingsStore
    private var debounceTask: Task<Void, Never>?
    private var cancellable: AnyCancellable?

    init(store: SettingsStore) {
        self.store = store
        self.draft = store.configuration
        // Changes saved elsewhere (a provider disabled from the tooltip's
        // failure row) must show up in an open settings window.
        cancellable = store.$configuration
            .dropFirst()
            .sink { [weak self] configuration in
                guard let self, self.draft != configuration else { return }
                self.draft = configuration
            }
    }

    var draftBinding: Binding<AppConfiguration> {
        Binding(get: { self.draft }, set: { self.draft = $0 })
    }

    func save() {
        debounceTask?.cancel()
        do {
            try store.save(draft)
        } catch {
            AppLogger.log("settings save failed: \(error)")
            let alert = NSAlert(error: error)
            alert.runModal()
        }
    }

    func debouncedSave() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    /// Everything back to defaults except the AI endpoint (URL, key, models):
    /// re-typing those is the one thing a reset must never cost the user.
    func resetToDefaults() {
        var defaults = AppConfiguration.defaultConfig
        defaults.baseURL = draft.baseURL
        defaults.apiKey = draft.apiKey
        defaults.textModel = draft.textModel
        defaults.screenshotModel = draft.screenshotModel
        draft = defaults
        save()
    }
}
