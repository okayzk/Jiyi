// Modified by Targo contributors.
import Foundation

extension AppConfiguration {
    func serviceMode(_ kind: TranslationProviderID) -> ServiceMode {
        guard isServiceEnabled(kind) else { return .off }
        return defaultProviderIDs.contains(kind.rawValue) ? .automatic : .onDemand
    }

    /// Whether `kind` is the only service still translating automatically,
    /// which must not be turned away from automatic.
    func isLastAutomaticService(_ kind: TranslationProviderID) -> Bool {
        serviceMode(kind) == .automatic
            && availableProviderKinds.filter { serviceMode($0) == .automatic }.count == 1
    }

    mutating func setServiceMode(_ mode: ServiceMode, for kind: TranslationProviderID) {
        let enabled = mode != .off
        if kind == .ai {
            aiEnabled = enabled
        } else if let index = apiProviders.firstIndex(where: { $0.kind == kind }) {
            apiProviders[index].enabled = enabled
        }
        defaultProviderIDs.removeAll { $0 == kind.rawValue }
        if mode == .automatic {
            defaultProviderIDs.append(kind.rawValue)
        }
    }

    /// Moves services as a list's `onMove` reports it.
    mutating func moveServices(fromOffsets source: IndexSet, toOffset destination: Int) {
        var order = orderedServices.map(\.rawValue)
        let moving = source.map { order[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for index in source.sorted(by: >) {
            order.remove(at: index)
        }
        order.insert(contentsOf: moving, at: insertAt)
        serviceOrder = order
    }

    /// Every service in `serviceOrder`, whether on or off.
    var orderedServices: [TranslationProviderID] {
        serviceOrder.compactMap(TranslationProviderID.init(rawValue:))
    }

    /// Whether a service is on: an API provider enabled and supported by
    /// this system, or AI switched on.
    func isServiceEnabled(_ kind: TranslationProviderID) -> Bool {
        if kind == .ai { return aiEnabled }
        guard kind.isRuntimeAvailable else { return false }
        return apiProviders.contains { $0.kind == kind && $0.enabled }
    }

    /// API providers that are on, in service order.
    var enabledAPIProviderKinds: [TranslationProviderID] {
        orderedServices.filter { $0 != .ai && isServiceEnabled($0) }
    }

    /// Every service the user could call right now, in service order.
    var availableProviderKinds: [TranslationProviderID] {
        orderedServices.filter { isServiceEnabled($0) }
    }

    /// Services invoked by a new translation. Intersects the saved default
    /// selection with what is currently available; falls back to everything
    /// available when the selection is empty or entirely unavailable.
    var defaultProviderKinds: [TranslationProviderID] {
        let available = availableProviderKinds
        let selected = available.filter { defaultProviderIDs.contains($0.rawValue) }
        return selected.isEmpty ? available : selected
    }
}
