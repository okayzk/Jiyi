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

    /// A provider failing this many times in a row collapses to one line
    /// with a Turn Off button instead of repeating its error.
    static let collapseAfterFailures = 3

    @Environment(\.tooltipTypography) private var typography
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    private let speaker = TooltipSpeaker()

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
        case .streaming(_, let output):
            if output.items.allSatisfy(\.isEmpty) {
                pending
            } else {
                items(output, font: font, color: color)
            }
        case .success(let output, _, _, _):
            items(output, font: font, color: color)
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
            ProgressView()
                .controlSize(.small)
                .scaleEffect(prominence == .primary ? 0.9 : 0.7)
                .frame(height: prominence == .primary ? typography.base + 6 : typography.base)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(L.pick("Translating", "正在翻译"))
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
        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 3)))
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

    /// The text to copy: the finished result, or nil while there is none.
    private var copyText: String? {
        guard case .success(let output, _, _, _) = segment.state else { return nil }
        let text = output.result.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// Switch and copy. The main result shows them always; secondary rows
    /// only under the pointer (VoiceOver finds them either way).
    private func trailingControls(alwaysVisible: Bool) -> some View {
        HStack(spacing: 2) {
            if let controls, !controls.switchTargets.isEmpty {
                SwitchMenuButton(
                    switchTargets: controls.switchTargets,
                    onSwitch: controls.onSwitch,
                    onAddAll: controls.onAddAll,
                    displayName: controls.displayName,
                    pointSize: typography.iconSize
                )
                .frame(
                    width: ResultIconStyle.hit(for: typography.iconSize),
                    height: ResultIconStyle.hit(for: typography.iconSize)
                )
            }
            if aiOptions?.explanationEnabled == true, segment.state.output.hasDescription {
                explanationToggle
            }
            if let copyText {
                CopyButton(text: copyText, tooltip: L.pick("Copy \(title)", "复制 \(title)"), isVisible: true)
            }
        }
        .opacity(alwaysVisible || hovering ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovering)
    }

    private var explanationToggle: some View {
        let expanded = aiOptions?.explanationExpanded ?? false
        return Button {
            aiOptions?.toggleExplanation()
        } label: {
            ResultGlyph(systemName: "text.bubble")
        }
        .buttonStyle(.borderless)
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
        Button {
            speaker.speak(aiOptions?.sourceText ?? "")
        } label: {
            Label(phonetic, systemImage: "speaker.wave.2.fill")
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
