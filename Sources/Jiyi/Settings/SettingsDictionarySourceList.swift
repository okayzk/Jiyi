// Modified by Targo contributors.
import AppKit
import SwiftUI

/// The dictionary sources in lookup order. Automatic sources are tried in
/// order and the first entry found is the card; on-demand ones wait in the
/// card's switch menu. Rows reorder by dragging, or with the Move Up / Move
/// Down actions in VoiceOver. Youdao's dot says whether it works, found by
/// looking a word up (its unofficial web signature can stop
/// working, not only the network). The macOS dictionary row instead offers
/// Install… while the English-Chinese dictionary is missing, checked again
/// whenever the user comes back from Dictionary.app.
struct SettingsDictionarySourceList: View {
    @EnvironmentObject private var services: SettingsServices
    @Binding var draft: AppConfiguration
    var save: () -> Void

    @State private var youdaoHealth: ProviderHealth = .unknown
    @State private var appleHealth: ProviderHealth = .unknown
    @State private var appleDictionaryName: String?
    @State private var showsInstallSheet = false

    var body: some View {
        let sources = draft.dictionarySources.map(\.source)
        SettingsReorderableList(items: sources, onMove: { source, destination in
            draft.moveDictionarySources(fromOffsets: source, toOffset: destination)
            save()
        }) { source, index in
            row(source, index: index)
        }
        .onAppear(perform: checkAppleDictionary)
        .task { await checkYoudao() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            checkAppleDictionary()
        }
        .sheet(isPresented: $showsInstallSheet) {
            DictionaryInstallSheet { showsInstallSheet = false }
        }
    }

    private func row(_ source: DictionarySource, index: Int) -> some View {
        HStack(spacing: 10) {
            SettingsDragHandle()
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(source.displayName)
                        .font(SettingsStyle.rowTitleFont)
                    if source == .youdao {
                        ProviderHealthIndicator(health: youdaoHealth)
                    }
                }
                Text(subtitle(source))
                    .font(SettingsStyle.rowSubtitleFont)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if source == .apple, case .unreachable = appleHealth {
                Button(L.pick("Install…", "安装…")) { showsInstallSheet = true }
                    .accessibilityIdentifier("settings.dictionary.install")
            }
            Picker(source.displayName, selection: modeBinding(source)) {
                ForEach(ServiceMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .labelsHidden()
            .frame(width: 120)
            .help(draft.isLastAutomaticDictionarySource(source)
                  ? L.pick("At least one source looks up automatically", "至少保留一个自动查询的来源")
                  : "")
            .accessibilityIdentifier("settings.dictionary.source.\(source.rawValue)")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(source.displayName)
        .accessibilityAction(named: L.pick("Move Up", "上移")) { move(from: index, by: -1) }
        .accessibilityAction(named: L.pick("Move Down", "下移")) { move(from: index, by: 1) }
    }

    private func subtitle(_ source: DictionarySource) -> String {
        switch source {
        case .youdao:
            return L.pick("Online, words and phrases", "在线查询，支持单词和短语")
        case .apple:
            switch appleHealth {
            case .unknown, .checking:
                return L.pick("Checking…", "检测中…")
            case .reachable:
                return appleDictionaryName ?? L.pick("Installed", "已安装")
            case .unreachable:
                return L.pick("English-Chinese dictionary not installed", "未安装英汉词典")
            }
        }
    }

    private func modeBinding(_ source: DictionarySource) -> Binding<ServiceMode> {
        Binding(
            get: { draft.dictionaryMode(source) },
            set: { mode in
                guard !(draft.isLastAutomaticDictionarySource(source) && mode != .automatic) else { return }
                draft.setDictionaryMode(mode, for: source)
                save()
            }
        )
    }

    private func move(from index: Int, by offset: Int) {
        let target = index + offset
        guard draft.dictionarySources.indices.contains(target) else { return }
        // `onMove` offsets: moving down lands after the target row.
        withAnimation {
            draft.moveDictionarySources(fromOffsets: IndexSet(integer: index), toOffset: offset > 0 ? target + 1 : target)
        }
        save()
    }

    private func checkYoudao() async {
        youdaoHealth = .checking
        do {
            youdaoHealth = try await services.probeYoudao()
                ? .reachable
                : .unreachable(L.pick("No entry returned", "没有返回释义"))
        } catch is CancellationError {
            youdaoHealth = .unknown
        } catch {
            youdaoHealth = .unreachable(error.localizedDescription)
        }
        AppLogger.log("dictionary health youdao=\(String(describing: youdaoHealth))")
    }

    /// Reads the installed dictionaries, a few milliseconds. The row keeps
    /// its last answer meanwhile, so the Install button doesn't blink.
    private func checkAppleDictionary() {
        let name = services.installedDictionaryName()
        appleDictionaryName = name
        appleHealth = name == nil ? .unreachable("Dictionary not installed") : .reachable
    }
}
