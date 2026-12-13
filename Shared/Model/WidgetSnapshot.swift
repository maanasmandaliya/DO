import Foundation

/// What the Home Screen widgets draw. The app writes it to the App Group after every
/// change; the widget extension only reads it (it can't open the SwiftData store,
/// because the models live in the app target).
struct WidgetSnapshot: Codable, Sendable {
    struct Task: Codable, Hashable, Identifiable, Sendable {
        var id: String
        var title: String
        var dueDate: Date?
        var hasDueTime: Bool
        var categoryID: String? = nil
    }

    struct Category: Codable, Hashable, Identifiable, Sendable {
        var id: String
        var name: String
        var symbol: String
        var colorHex: Int
    }

    struct Habit: Codable, Hashable, Identifiable, Sendable {
        var id: String
        var name: String
        var symbol: String
        var colorHex: Int
        /// Bitmask, bit 0 = Sunday.
        var weekdays: Int
        /// Start-of-day dates, trimmed to roughly the last year.
        var completions: [Date]
        var streak: Int
        /// The category this habit belongs to, if any (shared with tasks).
        var categoryID: String? = nil
    }

    /// Unfinished tasks in the app's order (today first, then upcoming).
    var tasks: [Task]
    var pendingCount: Int
    /// Categories in the app's order. Tasks and habits share them.
    var categories: [Category]
    var habits: [Habit]
    var updatedAt: Date

    static let empty = WidgetSnapshot(tasks: [], pendingCount: 0, categories: [], habits: [], updatedAt: .distantPast)

    static var url: URL { SharedStorage.containerURL.appending(path: "widget-snapshot.json") }

    static func load() -> WidgetSnapshot {
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return .empty }
        return snapshot
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: Self.url, options: .atomic)
    }
}

extension WidgetSnapshot.Task {
    var isOverdue: Bool {
        guard let dueDate else { return false }
        return hasDueTime ? dueDate < .now : dueDate < Calendar.current.startOfDay(for: .now)
    }

    /// "9:30", "Tomorrow", "Mon": short enough for a widget row.
    var dueLabel: String? {
        guard let dueDate else { return nil }
        let cal = Calendar.current
        if cal.isDateInToday(dueDate) {
            return hasDueTime ? dueDate.formatted(date: .omitted, time: .shortened) : "Today"
        }
        if cal.isDateInTomorrow(dueDate) { return "Tomorrow" }
        if cal.isDateInYesterday(dueDate) { return "Yesterday" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: .now), to: dueDate).day ?? 0
        if days > 0 && days < 7 { return dueDate.formatted(.dateTime.weekday(.abbreviated)) }
        return dueDate.formatted(.dateTime.day().month(.abbreviated))
    }
}

extension WidgetSnapshot.Habit {
    func isScheduled(on date: Date) -> Bool {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 = Sunday
        return weekdays & (1 << (weekday - 1)) != 0
    }

    var completionSet: Set<Date> { Set(completions) }
}
