import SwiftUI

/// Category chips under the filter bar: All, each category, and + to add one.
/// Long-press a chip to edit or delete it. The trailing menu switches grouping.
struct CategoryBar: View {
    let categories: [TaskCategory]
    @Binding var selection: String
    @Binding var groupByCategory: Bool
    let onNew: () -> Void
    let onEdit: (TaskCategory) -> Void
    /// What the trailing sort menu orders, e.g. "Tasks".
    var itemsName = "Tasks"
    /// The non-category ordering, shown first in the sort menu.
    var defaultOrder: (title: String, symbol: String) = ("By Date", "calendar")

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                chip(title: "All", symbol: "tray.full", color: DO.accent, onColor: DO.onAccent,
                     isOn: selection.isEmpty) {
                    selection = ""
                }
                ForEach(categories) { category in
                    chip(title: category.name, symbol: category.symbol, color: category.color,
                         isOn: selection == category.id.uuidString) {
                        selection = selection == category.id.uuidString ? "" : category.id.uuidString
                    }
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { onEdit(category) }
                    }
                }
                Button(action: onNew) {
                    Label(categories.isEmpty ? "New Category" : "New", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .overlay {
                            Capsule().strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                                .foregroundStyle(.secondary.opacity(0.6))
                        }
                }
                .buttonStyle(.plain)

                if !categories.isEmpty {
                    Menu {
                        Picker("Sort \(itemsName)", selection: $groupByCategory) {
                            Label(defaultOrder.title, systemImage: defaultOrder.symbol).tag(false)
                            Label("By Category", systemImage: "folder").tag(true)
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(groupByCategory ? AnyShapeStyle(DO.onAccent) : AnyShapeStyle(.secondary))
                            .frame(width: 36, height: 36)
                            .background {
                                if groupByCategory { Circle().fill(DO.accent) }
                            }
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .accessibilityLabel("Sort \(itemsName.lowercased())")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// `onColor` is the text color on the selected chip's fill.
    private func chip(title: String, symbol: String, color: Color, onColor: Color = .white, isOn: Bool,
                      action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.3)) { action() }
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(onColor) : AnyShapeStyle(.primary))
                .labelStyle(ChipLabelStyle(iconColor: isOn ? onColor : color))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background { if isOn { Capsule().fill(color) } }
                .glassEffect(.regular.interactive(), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct ChipLabelStyle: LabelStyle {
    let iconColor: Color

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.foregroundStyle(iconColor).font(.caption.weight(.bold))
            configuration.title
        }
    }
}
