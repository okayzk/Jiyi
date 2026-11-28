// Modified by Targo contributors.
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

    @State var descriptionExpanded = false
    @State var lastSeenSourceForExpansion = ""
    @State var sourceExpanded = false
    @State var othersExpanded = true
    @State private var lastSeenTranslationGeneration = 0
    /// A new window starts at the entrance's starting scale; see `entrance`.
    @State private var entranceScale: CGFloat = 0.94
    /// Natural content height of the visible chrome (true) and of the hidden
    /// measuring copy (false), deciding whether each needs to scroll.
    @State private var naturalHeights: [Bool: CGFloat] = [:]
    /// The translation whose changes may animate; see `transitionKey`.
    @State private var animatedGeneration = 0
    /// Follows `isPinnedNote`, but only inside its own animation; see `header`.
    @State var showsCloseButton = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState var inputFocused: Bool

    var typography: TooltipTypography {
        TooltipTypography(base: CGFloat(viewModel.configuration.tooltipTextSize))
    }

    var isInput: Bool {
        if case .input = viewModel.state { return true }
        return false
    }

    let horizontalInset: CGFloat = 16
    /// Text in an `NSTextView` starts this far in; the original and the
    /// placeholder match it so text doesn't shift when the editor opens.
    let editorTextInset: CGFloat = 5

    var body: some View {
        ZStack(alignment: .topLeading) {
            chrome(descriptionExpanded: descriptionExpanded, sourceExpanded: sourceExpanded,
                   othersExpanded: othersExpanded, isVisible: true)
                // A new translation replaces the last one outright; animating
                // that cross-faded the old text into the new placeholders.
                .transaction { transaction in
                    if viewModel.translationGeneration != animatedGeneration {
                        transaction.animation = nil
                        transaction.disablesAnimations = true
                    }
                }
                // Within one translation, results arriving, failing or being
                // switched move the whole chrome, glass included.
                .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.88), value: transitionKey)
                // The entrance grows from the corner nearest the text.
                .scaleEffect(entranceScale, anchor: layout.appearAnchor)

            // An invisible copy with everything expanded keeps the window at
            // the expanded size while only the visible chrome animates, so
            // the NSPanel never has to follow a disclosure frame by frame.
            if hasDisclosure {
                chrome(descriptionExpanded: true, sourceExpanded: true, othersExpanded: true, isVisible: false)
                    .environment(\.isTooltipMeasuringCopy, true)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .readSize(onContentSizeChange)
        // Pinned to the top: while a shrink is deferred the window is briefly
        // taller than the content, which SwiftUI would otherwise center.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .environment(\.tooltipTypography, typography)
        .onChange(of: viewModel.translationGeneration) { _, generation in
            animatedGeneration = generation
        }
        // Pinning swaps the root view while SwiftUI is still handling the pin
        // click. A layout change carried by that update only partly animated:
        // the language pair and the Original capsule jumped while the
        // capsule's text slid after them. A fresh animation afterwards moves
        // the whole strip together.
        // Pinning or unpinning keeps the same answer, so it isn't read again.
        .onChange(of: announcement) { _, text in
            if let text { TooltipAnnouncement.post(text) }
        }
        .onChange(of: isPinnedNote) { _, pinned in
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82)) {
                showsCloseButton = pinned
            }
        }
        .onAppear {
            showsCloseButton = isPinnedNote
            animatedGeneration = viewModel.translationGeneration
            sourceExpanded = viewModel.configuration.alwaysShowSource
            othersExpanded = !viewModel.configuration.foldsOtherResults
        }
        .onReceive(layout.$entrance) { entrance in
            apply(entrance)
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
        let stack = VStack(alignment: .leading, spacing: 10) {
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
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                naturalHeights[isVisible] = height
            }
        let height = naturalHeights[isVisible] ?? 0
        // 展开后需要滚动时，折叠状态也沿用同一个容器，避免点击原文时重建标题和词条。
        let expandedHeight = hasDisclosure ? naturalHeights[false] ?? 0 : 0
        let limit = layout.maxContentHeight
        return Group {
            if isVisible && max(height, expandedHeight) > limit {
                ScrollView { stack }
                    .frame(height: min(height, limit))
            } else {
                stack.frame(maxHeight: isVisible ? nil : limit, alignment: .top)
            }
        }
        .fixedSize(horizontal: true, vertical: true)
        .modifier(TooltipSurface(accentBorder: isPinnedNote))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
            if isVisible { onSurfaceChange() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isPinnedNote ? L.pick("Translation note", "翻译便签") : L.pick("Translation", "翻译"))
        .accessibilityIdentifier(isPinnedNote ? "tooltip.note" : "tooltip")
    }

    /// A slight spring from 94 % while the window fades in. The starting
    /// scale is set while the window is hidden, so the first visible frame
    /// is already small. Reduce Motion keeps the fade alone.
    private func apply(_ entrance: TooltipLayout.Entrance) {
        var instant = Transaction()
        instant.disablesAnimations = true
        switch entrance {
        case .hidden:
            withTransaction(instant) { entranceScale = reduceMotion ? 1 : 0.94 }
        case .shown(let animated):
            if animated, !reduceMotion {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) { entranceScale = 1 }
            } else {
                withTransaction(instant) { entranceScale = 1 }
            }
        }
    }

    private var hasDisclosure: Bool {
        hasRenderableDescription || canToggleSource || hasOtherResults
    }

    /// Two-tier width, see `TooltipSizing`. Every state of one translation
    /// (loading, dictionary lookup, results, editing) uses the same rule, so
    /// the window keeps its width and its side of the anchor.
    var preferredTooltipWidth: CGFloat {
        let source = isInput ? viewModel.inputDraft : viewModel.state.sourceText
        return TooltipSizing.preferredWidth(forSource: source, typography: typography)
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

}
