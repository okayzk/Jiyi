import SwiftUI

/// What a result row can do besides showing text. Nil for read-only rows
/// (the previous result under the editor).
struct ResultRowControls {
    var switchTargets: [TranslationProviderID]
    var onSwitch: (TranslationProviderID) -> Void
    var onAddAll: () -> Void
    /// AI is listed by its model name in the switch menu.
    var displayName: (TranslationProviderID) -> String
    /// Turns the provider off; offered once it keeps failing.
    var onDisable: (() -> Void)?
}

/// AI-only extras: the phonetic and the smart explanation.
struct ResultRowAIOptions {
    var phoneticEnabled: Bool
    var explanationEnabled: Bool
    var explanationExpanded: Bool
    var toggleExplanation: () -> Void
    var sourceText: String
}

/// One service's result, in one of two forms:
///   - primary: the main answer in large text, its service name and
///     controls on a quiet line underneath;
///   - secondary: service name in a left column, the text smaller and grey.
/// The same states (pending, streaming, finished, failed) render in both.
struct ResultRow: View {
    enum Prominence {
        case primary
        case secondary
    }

    let segment: ProviderSegment
    let title: String
    let prominence: Prominence
    var controls: ResultRowControls? = nil
    var aiOptions: ResultRowAIOptions? = nil
    /// Width of the secondary rows' name column, shared so the texts line up.
    var labelWidth: CGFloat? = nil
    var isSnapshot = false
    /// How many lines the main result will likely take, so its placeholder
    /// takes about the same room and nothing below moves when it lands.
    var expectedLines = 1

    /// A provider failing this many times in a row collapses to one line
    /// with a Turn Off button instead of repeating its error.
    static let collapseAfterFailures = 3

    @Environment(\.tooltipTypography) private var typography
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    @ObservedObject private var speaker = TooltipSpeaker.shared

    var body: some View {
        Group {
            switch prominence {
            case .primary: primaryBody
            case .secondary: secondaryBody
            }
        }
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityIdentifier("tooltip.result.\(segment.id.rawValue)")
    }

    // MARK: - Layouts

    private var primaryBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            content(font: typography.primary, color: .primary)
            HStack(spacing: 6) {
                Text(title)
                    .font(typography.label)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let phonetic = visiblePhonetic {
                    phoneticButton(phonetic)
                }
                Spacer(minLength: 8)
                trailingControls(alwaysVisible: true)
            }
            explanation
        }
    }

    private var secondaryBody: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(typography.label)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(width: labelWidth, alignment: .leading)
                    .help(title)
                content(font: typography.secondary, color: .secondary)
                trailingControls(alwaysVisible: false)
            }
            explanation
                .padding(.leading, (labelWidth ?? 0) + 10)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func content(font: Font, color: Color) -> some View {
        switch segment.state {
        case .loading:
            pending
        // Streaming and finished share one branch, so the text that streamed
        // in stays the same view when it completes instead of being redrawn.
        case .streaming(_, let output), .success(let output, _, _, _):
            if output.items.allSatisfy(\.isEmpty) && output.result.isEmpty {
                pending
            } else {
                // While streaming, keep the placeholder's room: the first
                // words are shorter than it, and collapsing to them only to
                // grow back as the text wraps made the rows below bounce.
                items(output, font: font, color: color)
                    .frame(minHeight: isStreaming ? placeholderHeight : nil, alignment: .topLeading)
            }
        case .failure(let error):
            if segment.consecutiveFailures >= Self.collapseAfterFailures {
                collapsedFailure(error)
            } else {
                SegmentFailureView(error: error)
            }
        }
    }

    @ViewBuilder
    private var pending: some View {
        if isSnapshot {
            Text(L.pick("(no result)", "（无结果）"))
                .font(typography.detail)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            switch prominence {
            case .primary:
                SkeletonLines(widths: primarySkeletonWidths, lineHeight: (typography.base + 3) * 1.25)
            case .secondary:
                SkeletonLines(widths: [0.75], lineHeight: (typography.base - 2) * 1.3)
            }
        }
    }

    private func items(_ output: TranslationOutput, font: Font, color: Color) -> some View {
        let lines = output.items.isEmpty ? [output.result] : output.items
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if lines.count > 1 {
                        Text("•").foregroundStyle(.tertiary).accessibilityHidden(true)
                    }
                    Text(TooltipMarkdown.render(line))
                        .foregroundStyle(color)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(font)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Fades in where the placeholder was; any slide reads as a jolt.
        .transition(.opacity)
    }

    private func collapsedFailure(_ error: DisplayError) -> some View {
        HStack(spacing: 7) {
            Text(L.pick(
                "Failed \(segment.consecutiveFailures) times in a row",
                "连续失败 \(segment.consecutiveFailures) 次"
            ))
            .font(typography.caption)
            .foregroundStyle(.secondary)
            .help(error.message ?? error.title)
            Spacer(minLength: 4)
            if let onDisable = controls?.onDisable {
                Button(L.pick("Turn Off", "停用"), action: onDisable)
                    .controlSize(.small)
                    .help(L.pick("Turn this service off in settings", "在设置中关闭这个服务"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Controls

    private var isSpeaking: Bool {
        speaker.speakingID?.hasPrefix("result|\(segment.id.rawValue)|") == true
    }

    /// The text to copy: the finished result, or nil while there is none.
    private var copyText: String? {
        guard case .success(let output, _, _, _) = segment.state else { return nil }
        let text = output.result.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private var isStreaming: Bool {
        if case .streaming = segment.state { return true }
        return false
    }

    private var placeholderHeight: CGFloat {
        switch prominence {
        case .primary:
            return SkeletonLines.height(lines: primarySkeletonWidths.count, lineHeight: (typography.base + 3) * 1.25)
        case .secondary:
            return SkeletonLines.height(lines: 1, lineHeight: (typography.base - 2) * 1.3)
        }
    }

    private var primarySkeletonWidths: [CGFloat] {
        switch expectedLines {
        case ...1: return [0.7]
        case 2: return [0.95, 0.55]
        default: return [0.95, 0.9, 0.5]
        }
    }

    /// Finished or failed: the row's controls belong on screen from here.
    private var isSettled: Bool {
        switch segment.state {
        case .success, .failure: return true
        case .loading, .streaming: return false
        }
    }

    /// Copy, speak and switch. They appear together, at once, when the row
    /// settles: copy and speak hold their place from the start, so nothing
    /// is inserted or pushed, and switch (the only control a failed row has)
    /// sits last. The main result then shows them always; secondary rows
    /// under the pointer. VoiceOver finds them either way.
    private func trailingControls(alwaysVisible: Bool) -> some View {
        let text = copyText ?? ""
        return HStack(spacing: 0) {
            if aiOptions?.explanationEnabled == true, segment.state.output.hasDescription {
                explanationToggle
            }
            Group {
                CopyButton(text: text, tooltip: L.pick("Copy \(title)", "复制 \(title)"), isVisible: true)
                SpeakButton(text: text, id: "result|\(segment.id.rawValue)|\(text)", label: L.pick("Read \(title) Aloud", "朗读 \(title)"))
            }
            .animation(nil) { $0.opacity(copyText == nil ? 0 : 1) }
            .allowsHitTesting(copyText != nil)
            .accessibilityHidden(copyText == nil)
            if let controls, !controls.switchTargets.isEmpty {
                SwitchMenuButton(
                    switchTargets: controls.switchTargets,
                    onSwitch: controls.onSwitch,
                    onAddAll: controls.onAddAll,
                    displayName: controls.displayName,
                    serviceID: segment.id
                )
            }
        }
        // A row being read aloud keeps its controls, so the moving speaker
        // shows which text it is and can be stopped. Only hovering fades;
        // settling shows the controls at once, with the text.
        .animation(nil) { content in
            content
                .opacity(isSettled && (alwaysVisible || hovering || isSpeaking) ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovering)
        }
        .allowsHitTesting(isSettled)
    }

    private var explanationToggle: some View {
        let expanded = aiOptions?.explanationExpanded ?? false
        return Button {
            aiOptions?.toggleExplanation()
        } label: {
            ResultGlyph(systemName: expanded ? "text.bubble.fill" : "text.bubble")
        }
        .buttonStyle(TooltipIconButtonStyle())
        .help(expanded ? L.pick("Hide explanation", "收起注释") : L.pick("Show explanation", "显示注释"))
        .accessibilityLabel(L.pick("Explanation", "注释"))
        .accessibilityValue(expanded ? L.pick("Shown", "已显示") : L.pick("Hidden", "已收起"))
    }

    private var visiblePhonetic: String? {
        guard aiOptions?.phoneticEnabled == true,
              let phonetic = segment.state.output.phonetic, !phonetic.isEmpty else { return nil }
        return phonetic
    }

    private func phoneticButton(_ phonetic: String) -> some View {
        let source = aiOptions?.sourceText ?? ""
        let id = "source|\(source)"
        return Button {
            speaker.toggle(source, id: id)
        } label: {
            HStack(spacing: 4) {
                SpeakerGlyph(isSpeaking: speaker.speakingID == id, size: typography.labelSize)
                Text(phonetic)
            }
            .font(typography.caption)
            .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .help(L.pick("Pronounce", "朗读"))
        .accessibilityLabel(L.pick("Pronounce, \(phonetic)", "朗读，\(phonetic)"))
    }

    @ViewBuilder
    private var explanation: some View {
        if let aiOptions, aiOptions.explanationEnabled,
           let description = segment.state.output.description, !description.isEmpty {
            CollapsibleSection(
                isExpanded: aiOptions.explanationExpanded,
                animation: .spring(response: 0.28, dampingFraction: 0.88)
            ) {
                TooltipDescription(markdown: description)
            }
        }
    }
}
