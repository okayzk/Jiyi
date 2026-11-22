import SwiftUI

/// Every font in the tooltip and pinned notes, derived from one base size
/// (`AppConfiguration.tooltipTextSize`, the translation text). Changing the
/// base scales the whole window, widths included, so proportions never drift.
struct TooltipTypography: Equatable {
    let base: CGFloat

    /// The size the window's widths and the dictionary card were tuned at.
    static let reference: CGFloat = 14

    init(base: CGFloat = CGFloat(AppConfiguration.defaultTooltipTextSize)) {
        self.base = base
    }

    /// Plain translation text: the screenshot result, the dictionary body.
    var translation: Font { .system(size: base) }
    /// The main result, the one answer the window is about.
    var primary: Font { .system(size: base + 3, weight: .medium) }
    /// The other services' results, deliberately quieter than the main one.
    var secondary: Font { .system(size: base - 2) }
    /// Original text under the language pair and in the editor.
    var source: Font { .system(size: base - 1) }
    /// Language pair, service names, footer buttons.
    var label: Font { .system(size: labelSize, weight: .medium) }
    /// Explanations, error details, secondary lines.
    var detail: Font { .system(size: base - 2) }
    /// Hints and counters.
    var caption: Font { .system(size: max(11, base - 3.5)) }

    var labelSize: CGFloat { (base * 0.8 * 2).rounded() / 2 }
    /// Point size of small inline glyphs (chevrons, warnings).
    var iconSize: CGFloat { (base * 0.75 * 2).rounded() / 2 }
    /// Point size of icon-button glyphs (header, result controls).
    var glyphSize: CGFloat { (base * 0.87 * 2).rounded() / 2 }

    /// A length tuned at `reference`, scaled to the current base.
    func scaled(_ value: CGFloat) -> CGFloat {
        (value * base / Self.reference).rounded()
    }

    /// A font size tuned at `reference`, scaled to the current base. Used by
    /// the dictionary card, whose editorial sizes keep their own ratios.
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: (size * base / Self.reference * 2).rounded() / 2, weight: weight)
    }
}

private struct TooltipTypographyKey: EnvironmentKey {
    static let defaultValue = TooltipTypography()
}

extension EnvironmentValues {
    var tooltipTypography: TooltipTypography {
        get { self[TooltipTypographyKey.self] }
        set { self[TooltipTypographyKey.self] = newValue }
    }
}
