// Modified by Targo contributors.
import Foundation

/// Width rules used by both the live tooltip and pinned notes.
///
/// The two views render the same kind of content (translation segments)
/// and would visibly drift if they computed widths independently. Anyone
/// changing the threshold or the wide/narrow values should do it here so
/// pinned notes stay visually consistent with the live tooltip they were
/// captured from. The widths are tuned at `TooltipTypography.reference`
/// and scale with the chosen text size.
enum TooltipSizing {
    /// Wide enough for a dictionary entry, so a word looked up first and
    /// translated after a miss keeps one width from first frame to last.
    static let narrowWidth: CGFloat = 360
    static let wideWidth: CGFloat = 480

    /// Long-source threshold: anything beyond ~one English sentence (or
    /// containing a newline) reads better in the wider column. Below this
    /// the narrow width gives single words / short phrases the tighter,
    /// more iconic look they deserve.
    static func preferredWidth(forSource source: String, typography: TooltipTypography) -> CGFloat {
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count > 80 || trimmed.contains("\n") {
            return typography.scaled(wideWidth)
        }
        return typography.scaled(narrowWidth)
    }
}
