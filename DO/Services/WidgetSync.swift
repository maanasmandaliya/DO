import Foundation
import WidgetKit

/// Writes the Home Screen widget snapshot and asks WidgetKit to redraw.
@MainActor
enum WidgetSync {
    static func refresh() {
        let buckets = TaskRepository.shared.buckets
        let cutoff = Calendar.current.date(byAdding: .day, value: -380, to: .now) ?? .distantPast

        let snapshot = WidgetSnapshot(
            // Every open task (within reason), so a widget showing one category still fills up.
            tasks: buckets.pending.prefix(300).map {
                .init(id: $0.id.uuidString, title: $0.title, dueDate: $0.dueDate, hasDueTime: $0.hasDueTime,
                      categoryID: $0.categoryID?.uuidString)
            },
            pendingCount: buckets.pending.count,
            categories: TaskRepository.shared.categories().map {
                .init(id: $0.id.uuidString, name: $0.name, symbol: $0.symbol, colorHex: $0.colorHex)
            },
            habits: HabitRepository.shared.allHabits()
                .sorted { $0.sortIndex < $1.sortIndex }
                .map {
                    .init(id: $0.id.uuidString, name: $0.name, symbol: $0.symbol, colorHex: $0.colorHex,
                          weekdays: $0.weekdays, completions: $0.completions.filter { $0 >= cutoff },
                          streak: $0.currentStreak, categoryID: $0.categoryID?.uuidString)
                },
            updatedAt: .now
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
