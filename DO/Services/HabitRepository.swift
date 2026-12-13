import Foundation
import SwiftData

/// The single place habits are written.
@MainActor
final class HabitRepository {
    static let shared = HabitRepository()

    private var context: ModelContext { Persistence.context }

    func habit(id: UUID) -> Habit? {
        var descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    func allHabits() -> [Habit] {
        (try? context.fetch(FetchDescriptor<Habit>())) ?? []
    }

    @discardableResult
    func add(name: String, symbol: String, colorHex: Int, weekdays: Int, categoryID: UUID? = nil) -> Habit? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, weekdays != 0 else { return nil }
        let maxIndex = allHabits().map(\.sortIndex).max() ?? 0
        let habit = Habit(name: trimmed, symbol: symbol, colorHex: colorHex,
                          weekdays: weekdays, sortIndex: maxIndex + 1, categoryID: categoryID)
        context.insert(habit)
        save()
        return habit
    }

    /// Marks or unmarks the habit for a day. Future days are ignored.
    func toggle(_ habit: Habit, on date: Date = .now) {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        guard day <= calendar.startOfDay(for: .now) else { return }
        if habit.isDone(on: day) {
            habit.completions.removeAll { calendar.isDate($0, inSameDayAs: day) }
        } else {
            habit.completions.append(day)
        }
        save()
    }

    func setCategory(_ habit: Habit, _ categoryID: UUID?) {
        habit.categoryID = categoryID
        save()
    }

    func didEdit(_ habit: Habit) {
        save()
    }

    func delete(_ habit: Habit) {
        context.delete(habit)
        save()
    }

    func move(_ habits: [Habit], from source: IndexSet, to destination: Int) {
        var items = habits
        items.move(fromOffsets: source, toOffset: destination)
        for (offset, item) in items.enumerated() {
            item.sortIndex = Double(offset)
        }
        save()
    }

    private func save() {
        do {
            try context.save()
        } catch {
            assertionFailure("Save failed: \(error)")
        }
        WidgetSync.refresh()
    }
}
