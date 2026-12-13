import SwiftUI
import WidgetKit

// MARK: - Timeline

/// What one To Do widget shows: every task, or one category's.
struct TodoList {
    var title: String
    var symbol: String
    var color: Color
    var tasks: [WidgetSnapshot.Task]
    var count: Int
    /// Filled only for "All Tasks", so each row can show its category's color.
    var categories: [String: WidgetSnapshot.Category] = [:]
    var isAll = false
    /// Set when the widget shows one category, so "+" adds to it.
    var categoryID: String? = nil

    var quickAddURL: URL {
        guard let categoryID else { return DOLink.quickAdd }
        return DOLink.quickAdd.appending(queryItems: [URLQueryItem(name: "category", value: categoryID)])
    }

    static func make(_ snapshot: WidgetSnapshot, category: TaskCategoryEntity?) -> TodoList {
        // A category deleted in the app falls back to all tasks.
        if let id = category?.id, let match = snapshot.categories.first(where: { $0.id == id }) {
            let tasks = snapshot.tasks.filter { $0.categoryID == id }
            return TodoList(title: match.name, symbol: match.symbol, color: Color(widgetHex: match.colorHex),
                            tasks: tasks, count: tasks.count, categoryID: id)
        }
        return TodoList(title: "To Do", symbol: "checklist", color: WidgetStyle.accent,
                        tasks: snapshot.tasks, count: snapshot.pendingCount,
                        categories: Dictionary(uniqueKeysWithValues: snapshot.categories.map { ($0.id, $0) }),
                        isAll: true)
    }
}

struct TodoEntry: TimelineEntry {
    let date: Date
    let list: TodoList
}

/// The app pushes reloads; a second entry at midnight keeps "Today"/"Tomorrow"
/// labels and overdue colors right.
struct TodoProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TodoEntry {
        TodoEntry(date: .now, list: .make(.sample, category: nil))
    }

    func snapshot(for configuration: TodoWidgetIntent, in context: Context) async -> TodoEntry {
        var snapshot = WidgetSnapshot.load()
        if context.isPreview && snapshot.tasks.isEmpty { snapshot = .sample }
        return TodoEntry(date: .now, list: .make(snapshot, category: configuration.category))
    }

    func timeline(for configuration: TodoWidgetIntent, in context: Context) async -> Timeline<TodoEntry> {
        let list = TodoList.make(WidgetSnapshot.load(), category: configuration.category)
        return Timeline(entries: [TodoEntry(date: .now, list: list),
                                  TodoEntry(date: WidgetStyle.nextMidnight, list: list)],
                        policy: .atEnd)
    }
}

// MARK: - Widget

struct TodoWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DOTodoWidget", intent: TodoWidgetIntent.self, provider: TodoProvider()) { entry in
            TodoWidgetView(list: entry.list)
                .containerBackground(for: .widget) { WidgetStyle.background }
                .widgetURL(DOLink.home)
        }
        .configurationDisplayName("To Do")
        .description("Your open tasks, all or one category. Tap a circle to complete one.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct TodoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let list: TodoList

    var body: some View {
        switch family {
        case .systemSmall: small
        case .systemMedium: medium
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: TodoAccessoryView(list: list)
        default: large
        }
    }

    // 2×2: title and count on top, a few tasks below.
    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(list.title).font(.headline).foregroundStyle(list.color).lineLimit(1)
                Spacer(minLength: 4)
                count(size: 24)
            }
            if list.tasks.isEmpty {
                allDone
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(list.tasks.prefix(4)) { TodoRow(task: $0, tint: tint($0), showsDue: false) }
                }
                Spacer(minLength: 0)
            }
        }
    }

    // 4×2: the list's badge and count on the left, tasks on the right.
    private var medium: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                ListBadge(symbol: list.symbol, color: list.isAll ? nil : list.color)
                Spacer(minLength: 0)
                count(size: 30)
                Text(list.title).font(.subheadline.weight(.semibold)).foregroundStyle(list.color)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .frame(width: 76, alignment: .leading)

            if list.tasks.isEmpty {
                allDone
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(list.tasks.prefix(4)) { TodoRow(task: $0, tint: tint($0), showsDue: true) }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // 4×4: a full list with separators, due labels and a quick-add button.
    private var large: some View {
        let shown = Array(list.tasks.prefix(9))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                ListBadge(symbol: list.symbol, color: list.isAll ? nil : list.color)
                Text(list.title).font(.title3.weight(.bold)).foregroundStyle(list.color).lineLimit(1)
                Spacer()
                count(size: 24)
                Link(destination: list.quickAddURL) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(list.color))
                }
                .padding(.leading, 6)
            }
            if shown.isEmpty {
                allDone
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, task in
                        if index > 0 { Divider().padding(.leading, 28) }
                        TodoRow(task: task, tint: tint(task), showsDue: true, label: label(task)).padding(.vertical, 6.5)
                    }
                }
                Spacer(minLength: 0)
                if list.count > shown.count {
                    Text("\(list.count - shown.count) more")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 28)
                }
            }
        }
    }

    private func count(size: CGFloat) -> some View {
        Text("\(list.count)")
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    /// In "All Tasks", each circle takes its task's category color.
    private func tint(_ task: WidgetSnapshot.Task) -> Color {
        task.categoryID.flatMap { list.categories[$0] }.map { Color(widgetHex: $0.colorHex) } ?? list.color
    }

    private func label(_ task: WidgetSnapshot.Task) -> String? {
        task.categoryID.flatMap { list.categories[$0] }?.name
    }

    private var allDone: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 28))
                .foregroundStyle(WidgetStyle.accent)
            Text("All done").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One reminder-style line: an open circle you can tap, the title, and its due label.
private struct TodoRow: View {
    let task: WidgetSnapshot.Task
    var tint: Color = WidgetStyle.accent
    let showsDue: Bool
    /// Category name, shown under the title on the large widget.
    var label: String? = nil

    var body: some View {
        HStack(spacing: 9) {
            Button(intent: ToggleTaskIntent(taskID: task.id)) {
                Circle()
                    .strokeBorder(task.isOverdue ? Color.red : tint, lineWidth: 1.6)
                    .frame(width: 18, height: 18)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.subheadline)
                    .lineLimit(1)
                if let label {
                    Text(label).font(.caption2).foregroundStyle(tint).lineLimit(1)
                }
            }
            if showsDue, let due = task.dueLabel {
                Spacer(minLength: 4)
                Text(due)
                    .font(.caption)
                    .foregroundStyle(task.isOverdue ? Color.red : .secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct ListBadge: View {
    var symbol = "checklist"
    var color: Color? = nil

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(color == nil ? WidgetStyle.onAccent : .white)
            .frame(width: 28, height: 28)
            .background(Circle().fill(color ?? WidgetStyle.accent))
            .widgetAccentable()
    }
}

// MARK: - Style

enum WidgetStyle {
    /// Black in Light Mode, white in Dark Mode, matching the app's black-and-white theme.
    static var accent: Color { Color(uiColor: .label) }
    /// Content drawn on an `accent` fill.
    static var onAccent: Color { Color(uiColor: .systemBackground) }
    static var background: Color { Color(uiColor: .systemBackground) }
    static var nextMidnight: Date { Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400) }
}

extension Color {
    init(widgetHex hex: Int) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension WidgetSnapshot {
    /// Shown in the widget gallery before the app has written anything.
    static var sample: WidgetSnapshot {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        func days(_ keep: (Int) -> Bool) -> [Date] {
            (0..<370).filter(keep).compactMap { cal.date(byAdding: .day, value: -$0, to: today) }
        }
        return WidgetSnapshot(
            tasks: [
                .init(id: "1", title: "Buy milk", dueDate: today, hasDueTime: false),
                .init(id: "2", title: "Call the dentist", dueDate: nil, hasDueTime: false),
                .init(id: "3", title: "Send invoice", dueDate: today.addingTimeInterval(86_400), hasDueTime: false),
            ],
            pendingCount: 3,
            categories: [],
            habits: [
                .init(id: "a", name: "Drink water", symbol: "drop.fill", colorHex: 0x5AA9FF,
                      weekdays: 0b111_1111, completions: days { ($0 * 7 + $0 / 3) % 5 != 0 }, streak: 4),
                .init(id: "b", name: "Read", symbol: "book.fill", colorHex: 0x34C77B,
                      weekdays: 0b111_1111, completions: days { ($0 * 3 + $0 / 4) % 4 != 1 }, streak: 2),
                .init(id: "c", name: "Walk", symbol: "figure.walk", colorHex: 0xFF7A59,
                      weekdays: 0b011_1110, completions: days { $0 % 3 != 2 }, streak: 6),
            ],
            updatedAt: .now
        )
    }
}
