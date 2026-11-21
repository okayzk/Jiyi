import AppKit
import SwiftUI

/// Tooltip body, shared by the live tooltip and pinned notes:
///   - header: language pair, the Original toggle, and refresh / pin /
///     settings (plus close on a note),
///   - the original (when shown), clickable to edit and re-translate,
///   - the dictionary card, then the main result large and the other
///     services' results compact underneath, or the screenshot result.
///
/// All sizing flows from `readSize` up into the panel controller, which
/// mirrors the SwiftUI fitting size into the NSPanel frame.
struct TranslationResultView: View {
    @ObservedObject var viewModel: TranslatorViewModel
    /// Caps the scrollable content height so the window never leaves the
    /// screen; owned and updated by the panel controller.
    @ObservedObject var layout: TooltipLayout
    var onClose: () -> Void
    var onContentSizeChange: (CGSize) -> Void = { _ in }
    /// Re-translates the given source, bypassing the cache.
    var onRefresh: (String) -> Void = { _ in }
    var onOpenSettings: () -> Void = {}
    /// Called with the typed text when the editor is submitted.
    var onSubmitInput: (String) -> Void = { _ in }
    /// Called when the original is clicked, to reopen it in the editor.
    var onEditSource: (String, TextSegments) -> Void = { _, _ in }
    /// Pinned notes swap Pin for Unpin, add Close, and get an accent edge.
    var isPinnedNote: Bool = false
    var onPin: () -> Void = {}
    var onUnpin: () -> Void = {}
    /// Called when the visible chrome changes size, including every frame of
    /// a disclosure animation, so the window can recompute its shadow.
    var onSurfaceChange: () -> Void = {}

    @State private var descriptionExpanded = false
    @State private var lastSeenSourceForExpansion = ""
    @State private var sourceExpanded = false
    @State private var othersExpanded = true
    @State private var lastSeenTranslationGeneration = 0
    @FocusState private var inputFocused: Bool

    private var typography: TooltipTypography {
        TooltipTypography(base: CGFloat(viewModel.configuration.tooltipTextSize))
    }

    private var isInput: Bool {
        if case .input = viewModel.state { return true }
        return false
    }

    private let horizontalInset: CGFloat = 16
    /// Text in an `NSTextView` starts this far in; the original and the
    /// placeholder match it so text doesn't shift when the editor opens.
    private let editorTextInset: CGFloat = 5

    var body: some View {
        ZStack(alignment: .topLeading) {
            chrome(descriptionExpanded: descriptionExpanded, sourceExpanded: sourceExpanded,
                   othersExpanded: othersExpanded, isVisible: true)

            // An invisible copy with everything expanded keeps the window at
            // the expanded size while only the visible chrome animates, so
            // the NSPanel never has to follow a disclosure frame by frame.
            if hasDisclosure {
                chrome(descriptionExpanded: true, sourceExpanded: true, othersExpanded: true, isVisible: false)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .readSize(onContentSizeChange)
        .environment(\.tooltipTypography, typography)
        .onAppear {
            sourceExpanded = viewModel.configuration.alwaysShowSource
            othersExpanded = !viewModel.configuration.foldsOtherResults
        }
        .onReceive(viewModel.$state) { state in
            syncExpansion(for: state)
        }
        .onReceive(viewModel.$translationGeneration) { generation in
            guard generation != lastSeenTranslationGeneration else { return }
            lastSeenTranslationGeneration = generation
            sourceExpanded = viewModel.configuration.alwaysShowSource
            othersExpanded = !viewModel.configuration.foldsOtherResults
        }
    }

    private func chrome(
        descriptionExpanded expanded: Bool,
        sourceExpanded showSource: Bool,
        othersExpanded showOthers: Bool,
        isVisible: Bool
    ) -> some View {
        // The scroll view takes the content's natural height and only
        // scrolls once that exceeds the room left on screen.
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header(sourceExpanded: showSource)
                sourceArea(sourceExpanded: showSource, isVisible: isVisible)
                // A result and the same result under its editor take the same
                // place in the tree, so opening or folding the original only
                // animates the box while the result slides.
                if let shown = shownResult {
                    textContent(shown.segments, descriptionExpanded: expanded,
                                othersExpanded: showOthers, interactive: shown.interactive)
                } else {
                    content()
                }
            }
            .padding(.horizontal, horizontalInset)
            .padding(.top, 10)
            .padding(.bottom, isInput ? 10 : 14)
            .frame(width: preferredTooltipWidth, alignment: .leading)
        }
        .frame(maxHeight: layout.maxContentHeight)
        .fixedSize(horizontal: true, vertical: true)
        .modifier(TooltipSurface(accentBorder: isPinnedNote))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
            if isVisible { onSurfaceChange() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isPinnedNote ? L.pick("Translation note", "翻译便签") : L.pick("Translation", "翻译"))
        .accessibilityIdentifier(isPinnedNote ? "tooltip.note" : "tooltip")
    }

    /// The result on screen: the translation itself, or, while its original
    /// is being edited, the same translation shown read-only underneath.
    private var shownResult: (segments: TextSegments, interactive: Bool)? {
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

    /// The original's box: the editor while editing (or typing fresh text),
    /// the read-only original when shown, nothing when folded.
    @ViewBuilder
    private func sourceArea(sourceExpanded showSource: Bool, isVisible: Bool) -> some View {
        // Grows in place from its top edge; sliding in from above would sweep
        // it across the header.
        let transition: AnyTransition = .opacity.combined(with: .scale(scale: 0.97, anchor: .top))
        if isInput {
            inputBox(isVisible: isVisible)
                .transition(transition)
        } else if showSource, case .text(let segments) = viewModel.state, !segments.source.isEmpty {
            sourceBlock(segments)
                .transition(transition)
        }
    }

    private var hasDisclosure: Bool {
        hasRenderableDescription || canToggleSource || hasOtherResults
    }

    /// Two-tier width, see `TooltipSizing`. Every state of one translation
    /// (loading, dictionary lookup, results, editing) uses the same rule, so
    /// the window keeps its width and its side of the anchor.
    private var preferredTooltipWidth: CGFloat {
        let source = isInput ? viewModel.inputDraft : viewModel.state.sourceText
        return TooltipSizing.preferredWidth(forSource: source, typography: typography)
    }

    // MARK: - Header

    /// The whole strip drags the window; its buttons sit above the handle.
    private func header(sourceExpanded showSource: Bool) -> some View {
        HStack(spacing: 8) {
            Text(headerTitle)
                .font(typography.label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityAddTraits(.isHeader)
            if canToggleSource {
                sourceToggle(expanded: isSourceOpen(showSource))
            }
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                if anyFromCache {
                    headerButton("arrow.clockwise", label: L.pick("Translate Again", "重新翻译"), id: "tooltip.refresh") {
                        onRefresh(viewModel.state.sourceText)
                    }
                }
                if isPinnedNote {
                    headerButton("pin.slash", label: L.pick("Unpin", "取消固定"), id: "tooltip.unpin", action: onUnpin)
                } else if canPin {
                    headerButton("pin", label: L.pick("Pin as Note", "固定为便签"), id: "tooltip.pin", action: onPin)
                }
                headerButton("gearshape", label: L.pick("Settings", "设置"), id: "tooltip.settings", action: onOpenSettings)
                if isPinnedNote {
                    headerButton("xmark", label: L.pick("Close", "关闭"), id: "tooltip.close", action: onClose)
                }
            }
            .padding(.trailing, -6)
        }
        .frame(minHeight: 24)
        .background(
            WindowDragHandle()
                .padding(.top, -10)
                .padding(.bottom, -6)
                .padding(.horizontal, -horizontalInset)
        )
    }

    /// Disclosure for the original: points right while folded, down while
    /// open, like every disclosure on the Mac. Folding it while editing
    /// leaves the editor without translating and folds the original too.
    private func sourceToggle(expanded: Bool) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                if case .input = viewModel.state {
                    sourceExpanded = false
                    viewModel.cancelSourceEditing()
                } else {
                    sourceExpanded.toggle()
                }
            }
        } label: {
            HStack(spacing: 3) {
                Text(L.pick("Original", "原文"))
                Image(systemName: "chevron.right")
                    .font(.system(size: typography.iconSize - 2, weight: .bold))
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .font(typography.label)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.primary.opacity(0.07)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(expanded ? L.pick("Hide the original", "收起原文") : L.pick("Show the original", "显示原文"))
        .accessibilityLabel(L.pick("Original", "原文"))
        .accessibilityValue(expanded ? L.pick("Shown", "已显示") : L.pick("Hidden", "已收起"))
        .accessibilityIdentifier("tooltip.sourceToggle")
    }

    private func headerButton(
        _ systemName: String,
        label: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: typography.iconSize + 1, weight: .medium))
        }
        .buttonStyle(TooltipIconButtonStyle())
        .help(label)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// The toggle shows on a text result, and while editing that result's
    /// original (not in a fresh "type to translate" editor).
    private var canToggleSource: Bool {
        switch viewModel.state {
        case .text(let segments):
            return !segments.source.isEmpty
        case .input:
            return viewModel.inputPrevious != nil
        default:
            return false
        }
    }

    /// Whether the original is open: always while editing it, otherwise as
    /// "Always Show Original" left it.
    private func isSourceOpen(_ showSource: Bool) -> Bool {
        if case .input = viewModel.state { return true }
        return showSource
    }

    private var headerTitle: String {
        switch viewModel.state {
        case .screenshotLoading(_, let model, _),
             .screenshotStreaming(_, _, let model, _),
             .screenshotSuccess(_, _, let model):
            return model.isEmpty ? Branding.appName : model
        case .text(let segments):
            return segments.languagePairLabel ?? Branding.appName
        case .input:
            return viewModel.inputPrevious?.languagePairLabel ?? L.pick("Type to Translate", "输入翻译")
        case .idle, .failure:
            return Branding.appName
        }
    }

    /// The original under the header, in the same box as the editor. It
    /// becomes editable when clicked, in place: taking keyboard focus as soon
    /// as it shows would pull typing away from the app the user is in.
    private func sourceBlock(_ segments: TextSegments) -> some View {
        Button {
            onEditSource(segments.source, segments)
        } label: {
            SourceBox {
                Text(segments.source)
                    .font(typography.source)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, editorTextInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                sourceHint(L.pick("Click to edit", "点击编辑"))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.pick("Original: \(segments.source)", "原文：\(segments.source)"))
        .accessibilityHint(L.pick("Opens the original for editing", "打开原文进行编辑"))
        .accessibilityIdentifier("tooltip.source")
    }

    private func sourceHint(_ text: String) -> some View {
        Text(text)
            .font(typography.caption)
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .accessibilityHidden(true)
    }

    private var canPin: Bool {
        switch viewModel.state {
        case .text(let segments):
            return segments.hasAnyContent
        case .screenshotStreaming(_, let output, _, _):
            return !output.result.isEmpty
        case .screenshotSuccess, .input:
            return true
        case .idle, .screenshotLoading, .failure:
            return false
        }
    }

    private var anyFromCache: Bool {
        guard case .text(let segments) = viewModel.state else { return false }
        return segments.allSegments.contains { segment in
            if case .success(_, _, true, _) = segment.state { return true }
            return false
        }
    }

    // MARK: - Body content

    @ViewBuilder
    private func content() -> some View {
        switch viewModel.state {
        case .idle:
            Text(L.pick("Select text, then press the translate shortcut", "选中文字，按下翻译快捷键"))
                .font(typography.detail)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .input, .text:
            // Drawn by `sourceArea` and `shownResult`.
            EmptyView()
        case .screenshotLoading(let message, _, _):
            HStack(spacing: 9) {
                ProgressView().controlSize(.small)
                Text(message)
                    .font(typography.translation)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .screenshotStreaming(_, let output, _, _):
            screenshotItems(output, isStreaming: true)
        case .screenshotSuccess(let output, _, _):
            screenshotItems(output, isStreaming: false)
        case .failure(let error):
            failureBlock(error)
        }
    }

    /// Segments in the user's service order.
    private func orderedSegments(_ segments: TextSegments) -> [ProviderSegment] {
        let order = viewModel.configuration.serviceOrder
        return segments.allSegments.sorted { a, b in
            (order.firstIndex(of: a.id.rawValue) ?? .max) < (order.firstIndex(of: b.id.rawValue) ?? .max)
        }
    }

    /// The main result: the first service in order that hasn't failed, so a
    /// dead first service doesn't leave an error as the window's answer.
    private func primarySegment(in ordered: [ProviderSegment]) -> ProviderSegment? {
        ordered.first { if case .failure = $0.state { return false } else { return true } } ?? ordered.first
    }

    private var hasOtherResults: Bool {
        guard case .text(let segments) = viewModel.state else { return false }
        return segments.allSegments.count > 1
    }

    @ViewBuilder
    private func textContent(
        _ segments: TextSegments,
        descriptionExpanded expanded: Bool,
        othersExpanded showOthers: Bool,
        interactive: Bool = true
    ) -> some View {
        let ordered = orderedSegments(segments)
        let dictionaryEntry: DictionaryEntry? = {
            if let dictionary = segments.dictionary, case .success(let entry) = dictionary.state {
                return entry
            }
            return nil
        }()
        // With a dictionary entry the card is the answer; every translation
        // is then secondary.
        let primary = dictionaryEntry == nil ? primarySegment(in: ordered) : nil
        let others = ordered.filter { $0.id != primary?.id }

        VStack(alignment: .leading, spacing: typography.scaled(12)) {
            if let dictionary = segments.dictionary, case .loading = dictionary.state {
                dictionaryLoadingRow
            }
            if let dictionaryEntry {
                DictionaryCard(entry: dictionaryEntry)
            }
            if segments.bothDisabled {
                if dictionaryEntry == nil {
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
                        isSnapshot: false
                    )
                }
                if !others.isEmpty {
                    if primary != nil || dictionaryEntry != nil {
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

    private func title(for segment: ProviderSegment) -> String {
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
    private var dictionaryLoadingRow: some View {
        ProgressView()
            .controlSize(.small)
            .scaleEffect(0.9)
            .frame(height: typography.base + 6)
            .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - Manual entry

    /// The editor, in the same box the original is shown in, with its submit
    /// button in the corner: Return translates, Shift-Return breaks the line.
    /// The hidden measuring copy gets plain text instead of a second editor,
    /// so focus can only ever land in the visible one.
    @ViewBuilder
    private func inputBox(isVisible: Bool) -> some View {
        let isEmpty = viewModel.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if !isVisible {
            SourceBox {
                Text(viewModel.inputDraft.isEmpty ? " " : viewModel.inputDraft)
                    .font(typography.source)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, editorTextInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                sourceHint(L.pick("Return to translate · Shift-Return for a new line", "回车翻译 · Shift+回车换行"))
                SourceBoxSymbol(systemName: "arrow.up.circle.fill")
            }
        } else {
            editorBox(isEmpty: isEmpty)
        }
    }

    private func editorBox(isEmpty: Bool) -> some View {
        SourceBox {
            TextEditor(text: $viewModel.inputDraft)
                .font(typography.source)
                .scrollContentBackground(.hidden)
                .focused($inputFocused)
                .frame(maxHeight: typography.scaled(160))
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .topLeading) {
                    if viewModel.inputDraft.isEmpty {
                        Text(L.pick("Type or paste text to translate", "输入或粘贴要翻译的文字"))
                            .font(typography.source)
                            .foregroundStyle(.tertiary)
                            .padding(.leading, editorTextInset)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(L.pick("Text to translate", "要翻译的文字"))
                .accessibilityHint(L.pick("Return translates, Shift-Return starts a new line", "回车翻译，Shift-回车换行"))
                .accessibilityIdentifier("tooltip.input")
                .onKeyPress(.return, phases: .down) { press in
                    if press.modifiers.contains(.shift) { return .ignored }
                    submitInput()
                    return .handled
                }
        } footer: {
            sourceHint(L.pick("Return to translate · Shift-Return for a new line", "回车翻译 · Shift+回车换行"))
            Button(action: submitInput) {
                SourceBoxSymbol(systemName: "arrow.up.circle.fill", isEnabled: !isEmpty)
            }
            .buttonStyle(.plain)
            .disabled(isEmpty)
            .help(L.pick("Translate (Return)", "翻译（回车）"))
            .accessibilityLabel(L.pick("Translate", "翻译"))
            .accessibilityIdentifier("tooltip.submit")
        }
        .onAppear {
            // Focus lands only once the panel is key; wait a turn for the
            // window to finish ordering front.
            DispatchQueue.main.async { inputFocused = true }
        }
    }

    private func submitInput() {
        let text = viewModel.inputDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        viewModel.inputDraft = ""
        onSubmitInput(text)
    }

    private func failureBlock(_ error: DisplayError) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: typography.iconSize + 1, weight: .semibold))
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(error.title)
                    .font(.system(size: typography.base - 1, weight: .semibold))
                if let message = error.message {
                    Text(message)
                        .font(typography.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Screenshot (AI vision) result

    @ViewBuilder
    private func screenshotItems(_ output: TranslationOutput, isStreaming: Bool) -> some View {
        let items = output.items
        if items.isEmpty || (items.count == 1 && items[0].isEmpty) {
            if isStreaming {
                ProgressView().controlSize(.small)
                    .accessibilityLabel(L.pick("Translating", "正在翻译"))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        if items.count > 1 {
                            Text("•").foregroundStyle(.tertiary).accessibilityHidden(true)
                        }
                        Text(TooltipMarkdown.render(item))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !isStreaming {
                            CopyButton(text: item)
                        }
                    }
                    .font(typography.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Explanation auto-expand

    /// Only the AI segment carries an explanation, and only when enabled.
    private var hasRenderableDescription: Bool {
        guard viewModel.configuration.smartExplanationEnabled,
              case .text(let segments) = viewModel.state,
              let description = segments.ai?.state.output.description else { return false }
        return !description.isEmpty
    }

    private func syncExpansion(for state: TranslationState) {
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
