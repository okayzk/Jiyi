// Modified by Targo contributors.
import SwiftUI

extension TranslationResultView {
    /// The result on screen: the translation itself, or, while its original
    /// is being edited, the same translation shown read-only underneath.
    var shownResult: (segments: TextSegments, interactive: Bool)? {
        switch viewModel.state {
        case .text(let segments):
            return (segments, true)
        case .input:
            guard let previous = viewModel.inputPrevious, previous.hasAnyContent else { return nil }
            return (previous, false)
        default:
            return nil
        }
    }

    /// Segments in display order (see `TextSegments.ordered(by:)`).
    func orderedSegments(_ segments: TextSegments) -> [ProviderSegment] {
        segments.ordered(by: viewModel.configuration.serviceOrder)
    }

    /// The main result: the first service in order that hasn't failed, so a
    /// dead first service doesn't leave an error as the window's answer.
    func primarySegment(in ordered: [ProviderSegment]) -> ProviderSegment? {
        ordered.first { if case .failure = $0.state { return false } else { return true } } ?? ordered.first
    }

    var hasOtherResults: Bool {
        guard case .text(let segments) = viewModel.state else { return false }
        return segments.allSegments.count > 1
    }

    @ViewBuilder
    func textContent(
        _ segments: TextSegments,
        descriptionExpanded expanded: Bool,
        othersExpanded showOthers: Bool,
        interactive: Bool = true
    ) -> some View {
        let ordered = orderedSegments(segments)
        let card = dictionaryCard(segments)
        // With a dictionary card the card is the answer; every translation
        // is then secondary, also while a switched source looks up or has no
        // entry, so the translations don't move with the switch.
        let primary = card == nil ? primarySegment(in: ordered) : nil
        let others = ordered.filter { $0.id != primary?.id }

        VStack(alignment: .leading, spacing: typography.scaled(12)) {
            if let dictionary = segments.dictionary, case .loading = dictionary.state, dictionary.requestedSource == nil {
                dictionaryLoadingRow
            }
            // One branch for every card state, so the card (and its switch)
            // stays the same view through a switch.
            if let card {
                DictionaryCard(
                    headword: card.headword,
                    source: card.source,
                    content: card.content,
                    switchTargets: interactive ? dictionarySwitchTargets(from: card.source) : [],
                    onSwitch: { viewModel.switchDictionarySource(to: $0) }
                )
            }
            if segments.bothDisabled {
                if card == nil {
                    emptyState
                }
            } else {
                if let primary {
                    ResultRow(
                        segment: primary,
                        title: title(for: primary),
                        prominence: .primary,
                        controls: interactive ? controls(for: primary, segments: segments) : nil,
                        aiOptions: aiOptions(for: primary, source: segments.source, expanded: expanded),
                        isSnapshot: false,
                        expectedLines: expectedResultLines(for: segments.source)
                    )
                }
                if !others.isEmpty {
                    if primary != nil || card != nil {
                        Divider()
                    }
                    SecondaryResultList(
                        segments: others,
                        canFold: interactive,
                        // The visible chrome follows the fold; the hidden
                        // measuring copy is always open.
                        expanded: Binding(get: { showOthers }, set: { othersExpanded = $0 }),
                        title: { title(for: $0) },
                        controls: { interactive ? controls(for: $0, segments: segments) : nil },
                        aiOptions: { aiOptions(for: $0, source: segments.source, expanded: expanded) },
                        isSnapshot: false
                    )
                }
            }
        }
    }

    /// A translation runs about as long as its source; estimate the main
    /// result's line count from the source's length against the line width.
    private func expectedResultLines(for source: String) -> Int {
        let lines = source.split(separator: "\n", omittingEmptySubsequences: true)
        let width = preferredTooltipWidth - 2 * horizontalInset
        // How many full-width characters fit on a line of the main result.
        let perLine = max(1, width / (typography.base + 3))
        // An English character becomes about 0.4 of a Chinese one; a Chinese
        // character becomes about 1.3 full widths of English.
        let estimate = lines.reduce(0) { total, line in
            let weight = line.unicodeScalars.reduce(0.0) { $0 + ($1.value < 0x2E80 ? 0.42 : 1.3) }
            return total + max(1, Int((CGFloat(weight) / perLine).rounded(.up)))
        }
        return min(3, max(1, estimate))
    }

    func title(for segment: ProviderSegment) -> String {
        segment.modelHint ?? segment.displayName
    }

    private func controls(for segment: ProviderSegment, segments: TextSegments) -> ResultRowControls {
        let usedIDs = Set(segments.allSegments.map(\.id))
        return ResultRowControls(
            switchTargets: viewModel.configuration.availableProviderKinds.filter { !usedIDs.contains($0) },
            onSwitch: { newID in viewModel.switchProvider(from: segment.id, to: newID) },
            onAddAll: { viewModel.addAllAvailableProviders() },
            displayName: { id in
                guard id == .ai else { return id.displayName }
                let model = viewModel.configuration.textModel.trimmingCharacters(in: .whitespacesAndNewlines)
                return model.isEmpty ? "AI" : model
            },
            onDisable: segment.id == .ai ? nil : { viewModel.disableAPIProvider(segment.id) }
        )
    }

    private func aiOptions(for segment: ProviderSegment, source: String, expanded: Bool) -> ResultRowAIOptions? {
        guard segment.id == .ai else { return nil }
        return ResultRowAIOptions(
            phoneticEnabled: viewModel.configuration.phoneticEnabled,
            explanationEnabled: viewModel.configuration.smartExplanationEnabled,
            explanationExpanded: expanded,
            toggleExplanation: {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                    descriptionExpanded.toggle()
                }
            },
            sourceText: source
        )
    }

    /// Placeholder while a dictionary lookup is in flight, drawn like a
    /// result that is still loading so a miss that falls back to translation
    /// doesn't change the window.
    /// The dictionary card's headline and content: an entry, a switched
    /// source still looking up or without an entry. Nil while the automatic
    /// lookup runs (a plain placeholder) or when there is no card.
    private func dictionaryCard(
        _ segments: TextSegments
    ) -> (headword: String, source: DictionarySource, content: DictionaryCard.Content)? {
        guard let dictionary = segments.dictionary else { return nil }
        let query = segments.source.trimmingCharacters(in: .whitespacesAndNewlines)
        switch dictionary.state {
        case .success(let entry):
            return (entry.headword, entry.source, .entry(entry))
        case .notFound(let source):
            return (query, source, .notFound)
        case .loading:
            return dictionary.requestedSource.map { (query, $0, .loading) }
        }
    }

    /// Sources the card can switch to: the others that aren't off.
    private func dictionarySwitchTargets(from current: DictionarySource) -> [DictionarySource] {
        viewModel.configuration.availableDictionarySources.filter { $0 != current }
    }

    private var dictionaryLoadingRow: some View {
        SkeletonLines(widths: [0.45, 0.9, 0.6], lineHeight: (typography.base + 3) * 1.25)
            .accessibilityLabel(L.pick("Looking up", "正在查词"))
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.pick("No service turned on", "没有开启任何翻译服务"))
                .font(.system(size: typography.base - 1, weight: .semibold))
            Text(L.pick(
                "Turn on a service in Settings → Translation.",
                "请在设置 → 翻译中开启服务。"
            ))
            .font(typography.detail)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            Button(L.pick("Open Settings", "打开设置"), action: onOpenSettings)
                .controlSize(.small)
        }
    }

    // MARK: - Explanation auto-expand

    /// Only the AI segment carries an explanation, and only when enabled.
    var hasRenderableDescription: Bool {
        guard viewModel.configuration.smartExplanationEnabled,
              case .text(let segments) = viewModel.state,
              let description = segments.ai?.state.output.description else { return false }
        return !description.isEmpty
    }

    func syncExpansion(for state: TranslationState) {
        let source = state.sourceText
        guard !source.isEmpty else { return }

        if source != lastSeenSourceForExpansion {
            lastSeenSourceForExpansion = source
            descriptionExpanded = viewModel.configuration.smartExplanationExpandedByDefault
        }

        // An untranslatable AI answer explains why in its description, so
        // open it.
        if case .text(let segments) = state,
           let ai = segments.ai,
           case .success(let output, _, _, _) = ai.state,
           output.untranslatable,
           viewModel.configuration.smartExplanationEnabled,
           output.hasDescription,
           !descriptionExpanded {
            descriptionExpanded = true
        }
    }
}
