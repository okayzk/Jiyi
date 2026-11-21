import SwiftUI

/// Every translation service in one list. The order is the order results
/// appear in, so the first service that is on gives the main result; each
/// row's menu says whether the service translates automatically, only when
/// picked from a result's switch menu, or not at all. Rows reorder by
/// dragging, or with the Move Up / Move Down actions in VoiceOver.
struct SettingsServiceList: View {
    @Binding var draft: AppConfiguration
    var save: () -> Void

    @ObservedObject private var health = ProviderHealthMonitor.shared

    private let rowHeight: CGFloat = 44

    var body: some View {
        let services = draft.orderedServices
        List {
            ForEach(services, id: \.self) { kind in
                row(kind, index: services.firstIndex(of: kind) ?? 0, count: services.count)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .overlay(alignment: .bottom) {
                        if kind != services.last {
                            // Same span as the other groups' dividers.
                            Divider()
                        }
                    }
            }
            .onMove { source, destination in
                draft.moveServices(fromOffsets: source, toOffset: destination)
                save()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .frame(height: CGFloat(services.count) * rowHeight)
        // AppKit's table cells pad each row by about 9 pt; cancel it so the
        // rows line up with the other groups' edges.
        .padding(.horizontal, -9)
        .onAppear { health.checkAPIProviders() }
    }

    private func row(_ kind: TranslationProviderID, index: Int, count: Int) -> some View {
        let name = serviceName(kind)
        return HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(SettingsStyle.rowTitleFont)
                    if kind == .google || kind == .microsoft || kind == .deepl {
                        ProviderHealthIndicator(health: health.status(for: kind))
                    }
                }
                if let subtitle = subtitle(kind) {
                    Text(subtitle)
                        .font(SettingsStyle.rowSubtitleFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Picker(name, selection: modeBinding(kind)) {
                ForEach(ServiceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .labelsHidden()
            .frame(width: 120)
            .disabled(!kind.isRuntimeAvailable)
            .help(draft.isLastAutomaticService(kind)
                  ? L.pick("At least one service translates automatically", "至少保留一个自动翻译的服务")
                  : "")
            .accessibilityIdentifier("settings.translation.service.\(kind.rawValue)")
        }
        .frame(height: rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
        .accessibilityAction(named: L.pick("Move Up", "上移")) { move(from: index, by: -1) }
        .accessibilityAction(named: L.pick("Move Down", "下移")) { move(from: index, by: 1) }
    }

    private func modeBinding(_ kind: TranslationProviderID) -> Binding<ServiceMode> {
        Binding(
            get: { draft.serviceMode(kind) },
            set: { mode in
                guard !(draft.isLastAutomaticService(kind) && mode != .automatic) else { return }
                draft.setServiceMode(mode, for: kind)
                save()
            }
        )
    }

    private func move(from index: Int, by offset: Int) {
        let target = index + offset
        guard draft.orderedServices.indices.contains(target) else { return }
        // `onMove` offsets: moving down lands after the target row.
        withAnimation {
            draft.moveServices(fromOffsets: IndexSet(integer: index), toOffset: offset > 0 ? target + 1 : target)
        }
        save()
    }

    private func serviceName(_ kind: TranslationProviderID) -> String {
        kind == .ai ? "AI" : kind.displayName
    }

    private func subtitle(_ kind: TranslationProviderID) -> String? {
        switch kind {
        case .ai:
            let model = draft.textModel.trimmingCharacters(in: .whitespacesAndNewlines)
            return model.isEmpty ? L.pick("Model not set", "尚未设置模型") : model
        case .system:
            return kind.isRuntimeAvailable
                ? L.pick("On this Mac", "在本机翻译")
                : L.pick("Requires macOS 26", "需要 macOS 26")
        case .google, .microsoft, .deepl:
            return nil
        }
    }
}
