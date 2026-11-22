import AppKit
import SwiftUI

/// Shared metrics for every settings pane. The window follows the system
/// settings form: equally wide panes, groups of rows on a rounded backing,
/// the name on the left and the control on the right.
enum SettingsStyle {
    static let paneWidth: CGFloat = 480
    /// Taller panes scroll inside the window instead of growing past this.
    static let maxPaneHeight: CGFloat = 640
    static let pagePadding: CGFloat = 20
    static let groupSpacing: CGFloat = 16
    static let groupCornerRadius: CGFloat = 10
    static let groupInset: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 8
    static let rowMinHeight: CGFloat = 38
    static let disabledOpacity: Double = 0.45
    static let textFieldWidth: CGFloat = 250
    /// Menu pickers share one width. Hugging their title broke when a pane
    /// was laid out before its menu existed, leaving a one-letter popup.
    static let pickerWidth: CGFloat = 170
    static let numberFieldWidth: CGFloat = 80

    static let sectionTitleFont = Font.system(size: 13, weight: .semibold)
    static let rowTitleFont = Font.system(size: 13)
    static let rowSubtitleFont = Font.system(size: 11)
    static let bodyFont = Font.system(size: 11)

    /// Kept at zero for rows inside a group: the group already insets its
    /// rows, so a row never pads itself horizontally.
    static let rowHorizontalPadding: CGFloat = 0
}
