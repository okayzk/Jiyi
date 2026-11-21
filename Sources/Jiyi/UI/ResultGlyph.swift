import SwiftUI

/// One result-control glyph inside its hit area, sized from the tooltip
/// typography. Buttons wrap it; it is also the copy feedback checkmark.
struct ResultGlyph: View {
    let systemName: String
    var rotation: Double = 0
    var tint: AnyShapeStyle = AnyShapeStyle(ResultIconStyle.tint)

    @Environment(\.tooltipTypography) private var typography

    var body: some View {
        let hit = ResultIconStyle.hit(for: typography.iconSize)
        Image(systemName: systemName)
            .font(.system(size: typography.iconSize, weight: ResultIconStyle.fontWeight(for: systemName)))
            .foregroundStyle(tint)
            .rotationEffect(.degrees(rotation))
            .frame(width: hit, height: hit)
            .contentShape(Rectangle())
    }
}
