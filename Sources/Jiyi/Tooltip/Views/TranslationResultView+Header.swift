// Modified by Targo contributors.
import SwiftUI

extension TranslationResultView {
    // MARK: - Header

    /// The whole strip drags the window; its buttons sit above the handle.
    func header(sourceExpanded showSource: Bool) -> some View {
        HStack(spacing: 8) {
            // A note's close button sits where a Mac window keeps it, so
            // pinning never pushes the pin away from under the pointer.
            if showsCloseButton {
                headerButton("xmark.circle.fill", isProminent: true, label: L.pick("Close", "关闭"), id: "tooltip.close", action: onClose)
                    .padding(.leading, -6)
                    .padding(.trailing, -4)
                    // Grows from the edge as the language pair slides away,
                    // instead of sitting on top of it for the first frames.
                    .transition(.opacity.combined(with: .scale(scale: 0.4, anchor: .leading)))
            }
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
                if isPinnedNote || canPin {
                    // One button in both states, so pinning animates: the pin
                    // fills, like any control that is on, and leans in.
                    headerButton(
                        isPinnedNote ? "pin.fill" : "pin",
                        tilt: isPinnedNote ? 45 : 0,
                        replacesSymbol: false,
                        label: isPinnedNote ? L.pick("Unpin", "取消固定") : L.pick("Pin as Note", "固定为便签"),
                        id: "tooltip.pin",
                        action: isPinnedNote ? onUnpin : onPin
                    )
                    .accessibilityValue(isPinnedNote ? L.pick("Pinned", "已固定") : "")
                }
                headerButton("gearshape", motion: .spin, label: L.pick("Settings", "设置"), id: "tooltip.settings", action: onOpenSettings)
            }
            .padding(.trailing, -ResultIconStyle.trailingOutset)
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
        motion: ResultGlyph.Motion = .none,
        tilt: Double = 0,
        replacesSymbol: Bool = true,
        isProminent: Bool = false,
        label: String,
        id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ResultGlyph(
                systemName: systemName,
                motion: motion,
                tilt: tilt,
                replacesSymbol: replacesSymbol,
                isProminent: isProminent
            )
        }
        .buttonStyle(TooltipIconButtonStyle())
        .help(label)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    /// The toggle shows on a text result, and while editing that result's
    /// original (not in a fresh "type to translate" editor).
    var canToggleSource: Bool {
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
}
