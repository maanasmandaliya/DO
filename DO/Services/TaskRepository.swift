import Foundation
import SwiftData

/// The single place tasks are mutated. Every write saves, reschedules the
/// task's reminder and refreshes the Live Activity, so the app, Shortcuts and
/// the Lock Screen never drift apart.
@MainActor
final class TaskRepository {
    static let shared = TaskRepository()

    private var context: ModelContext { Persistence.context }

    func allTasks() -> [TaskItem] {
        (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
    }

    func task(id: UUID) -> TaskItem? {
        var descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    var buckets: TaskBuckets { TaskBuckets(allTasks()) }

    // MARK: Writes

    @discardableResult
    func add(title: String, notes: String = "", dueDate: Date? = nil, hasDueTime: Bool = false,
             reminderDate: Date? = nil, categoryID: UUID? = nil) -> TaskItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // New tasks go to the top of their section.
        let minIndex = allTasks().map(\.sortIndex).min() ?? 0
        let task = TaskItem(title: trimmed, notes: notes, dueDate: dueDate, hasDueTime: hasDueTime,
                            reminderDate: reminderDate, sortIndex: minIndex - 1, categoryID: categoryID)
        context.insert(task)
        commit(changed: task)
        return task
    }

    func setCompleted(_ task: TaskItem, _ completed: Bool) {
        task.isCompleted = completed
        task.completedAt = completed ? .now : nil
        commit(changed: task)
    }

    func toggle(_ task: TaskItem) {
        setCompleted(task, !task.isCompleted)
    }

    /// Moves a task to Recently Deleted. It can be restored for 30 days.
    func delete(_ task: TaskItem) {
        NotificationService.cancel(taskID: task.id)
        task.deletedAt = .now
        commit(changed: nil)
    }

    /// Moves every completed task to Recently Deleted.
    func deleteCompleted() {
        for task in allTasks() where task.isCompleted && !task.isDeleted {
            NotificationService.cancel(taskID: task.id)
            task.deletedAt = .now
        }
        commit(changed: nil)
    }

    /// Brings a task back from Recently Deleted.
    func restore(_ task: TaskItem) {
        task.deletedAt = nil
        commit(changed: task)
    }

    /// Removes a task for good.
    func deletePermanently(_ task: TaskItem) {
        NotificationService.cancel(taskID: task.id)
        context.delete(task)
        commit(changed: nil)
    }

    /// Empties Recently Deleted.
    func emptyRecentlyDeleted() {
        for task in allTasks() where task.isDeleted {
            context.delete(task)
        }
        commit(changed: nil)
    }

    /// Drops tasks that have sat in Recently Deleted longer than the retention period.
    func purgeExpiredDeleted() {
        let cutoff = Date.now.addingTimeInterval(-TaskItem.deletedRetention)
        let expired = allTasks().filter { ($0.deletedAt ?? .distantFuture) < cutoff }
        guard !expired.isEmpty else { return }
        expired.forEach(context.delete)
        commit(changed: nil)
    }

    /// Persists in-place edits made by the editor sheet.
    func didEdit(_ task: TaskItem) {
        commit(changed: task)
    }

    /// Reorders a section after a drag and drop.
    func move(_ section: [TaskItem], from source: IndexSet, to destination: Int) {
        var items = section
        items.move(fromOffsets: source, toOffset: destination)
        let base = section.map(\.sortIndex).min() ?? 0
        for (offset, item) in items.enumerated() {
            item.sortIndex = base + Double(offset)
        }
        commit(changed: nil)
    }

    /// Completes the first pending task (used by the "Complete Next Task" shortcut).
    @discardableResult
    func completeNext(in categoryID: UUID? = nil) -> TaskItem? {
        guard let next = pending(in: categoryID).first else { return nil }
        setCompleted(next, true)
        return next
    }

    /// Pending tasks, optionally only those in one category.
    func pending(in categoryID: UUID?) -> [TaskItem] {
        let pending = buckets.pending
        guard let categoryID else { return pending }
        return pending.filter { $0.categoryID == categoryID }
    }

    // MARK: Categories

    func category(id: UUID) -> TaskCategory? {
        categories().first { $0.id == id }
    }

    func categories() -> [TaskCategory] {
        let all = (try? context.fetch(FetchDescriptor<TaskCategory>())) ?? []
        return all.sorted { ($0.sortIndex, $0.createdAt) < ($1.sortIndex, $1.createdAt) }
    }

    @discardableResult
    func addCategory(name: String, symbol: String, colorHex: Int) -> TaskCategory? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let maxIndex = categories().map(\.sortIndex).max() ?? 0
        let category = TaskCategory(name: trimmed, symbol: symbol, colorHex: colorHex, sortIndex: maxIndex + 1)
        context.insert(category)
        commit(changed: nil)
        return category
    }

    /// Persists in-place edits to a category.
    func didEdit(_ category: TaskCategory) {
        commit(changed: nil)
    }

    /// Removes a category. Its tasks and habits stay, without a category.
    func deleteCategory(_ category: TaskCategory) {
        let id = category.id
        for task in allTasks() where task.categoryID == id { task.categoryID = nil }
        for habit in HabitRepository.shared.allHabits() where habit.categoryID == id { habit.categoryID = nil }
        context.delete(category)
        commit(changed: nil)
    }

    func setCategory(_ task: TaskItem, _ categoryID: UUID?) {
        task.categoryID = categoryID
        commit(changed: nil)
    }

    // MARK: Plumbing

    private func commit(changed task: TaskItem?) {
        do {
            try context.save()
        } catch {
            assertionFailure("Save failed: \(error)")
        }
        if let task { NotificationService.sync(task) }
        LiveActivityManager.shared.scheduleSync()
        WidgetSync.refresh()
        // Keeps Siri phrases like "Add a Work task in DO" in step with the categories.
        DOShortcuts.updateAppShortcutParameters()
    }
}

/// Entry point for `ToggleTaskIntent`, which lives in the shared folder.
enum TaskIntentBridge {
    @MainActor
    static func toggle(taskID: String) async {
        guard let id = UUID(uuidString: taskID), let task = TaskRepository.shared.task(id: id) else { return }
        TaskRepository.shared.toggle(task)
        await LiveActivityManager.shared.sync()
    }
}
