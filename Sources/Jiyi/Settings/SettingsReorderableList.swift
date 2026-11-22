import SwiftUI

/// A group of rows the user reorders by dragging, drawn like the other
/// settings groups: rows flush with the group's edges, dividers between them.
/// Callers add Move Up / Move Down accessibility actions to their rows.
struct SettingsReorderableList<Item: Hashable, Row: View>: View {
    let items: [Item]
    var rowHeight: CGFloat = 44
    let onMove: (IndexSet, Int) -> Void
    @ViewBuilder let row: (Item, Int) -> Row

    var body: some View {
        List {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                row(item, index)
                    .frame(height: rowHeight)
                    .contentShape(Rectangle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .overlay(alignment: .bottom) {
                        if index < items.count - 1 {
                            // Same span as the other groups' dividers.
                            Divider()
                        }
                    }
            }
            .onMove(perform: onMove)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDisabled(true)
        .frame(height: CGFloat(items.count) * rowHeight)
        // AppKit's table cells pad each row by about 9 pt; cancel it so the
        // rows line up with the other groups' edges.
        .padding(.horizontal, -9)
    }
}

/// The drag handle at the start of a reorderable row.
struct SettingsDragHandle: View {
    var body: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}
