import Foundation
import SwiftData

@Model
final class TaskItem {
    var id: UUID = UUID()
    var title: String = ""
    var notes: String = ""
    var isCompleted: Bool = false
    var completedAt: Date?
    var createdAt: Date = Date()
    /// Day (and optionally time) the task is due.
    var dueDate: Date?
    /// Whether `dueDate`'s time component is meaningful.
    var hasDueTime: Bool = false
    var reminderDate: Date?
    /// Manual order within a section. Lower comes first.
    var sortIndex: Double = 0
    /// Set when the task is moved to Recently Deleted. Purged after 30 days.
    var deletedAt: Date?
    /// The `TaskCategory` this task belongs to, if any.
    var categoryID: UUID?

    init(title: String, notes: String = "", dueDate: Date? = nil, hasDueTime: Bool = false,
         reminderDate: Date? = nil, sortIndex: Double = 0, categoryID: UUID? = nil) {
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.hasDueTime = hasDueTime
        self.reminderDate = reminderDate
        self.sortIndex = sortIndex
        self.categoryID = categoryID
    }
}

extension TaskItem {
    /// How long a task stays in Recently Deleted before it is removed for good.
    static let deletedRetention: TimeInterval = 30 * 86_400

    var isDeleted: Bool { deletedAt != nil }

    /// "29 days left" style label for Recently Deleted rows.
    var daysUntilPurge: Int {
        guard let deletedAt else { return 0 }
        let remaining = deletedAt.addingTimeInterval(Self.deletedRetention).timeIntervalSinceNow
        return max(0, Int((remaining / 86_400).rounded(.up)))
    }

    var isOverdue: Bool {
        guard !isCompleted, let dueDate else { return false }
        if hasDueTime { return dueDate < .now }
        return dueDate < Calendar.current.startOfDay(for: .now)
    }

    /// "Today" holds undated tasks, tasks due today and anything overdue.
    var isForToday: Bool {
        guard let dueDate else { return true }
        return dueDate < Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400)
    }

    /// Short label for rows and the Live Activity ("9:30", "Tomorrow", "Fri 12").
    var dueLabel: String? {
        guard let dueDate else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(dueDate) {
            return hasDueTime ? dueDate.formatted(date: .omitted, time: .shortened) : "Today"
        }
        if calendar.isDateInTomorrow(dueDate) {
            return hasDueTime ? "Tmrw " + dueDate.formatted(date: .omitted, time: .shortened) : "Tomorrow"
        }
        if calendar.isDateInYesterday(dueDate) { return "Yesterday" }
        if let days = calendar.dateComponents([.day], from: .now, to: dueDate).day, (0..<6).contains(days) {
            return dueDate.formatted(.dateTime.weekday(.abbreviated))
        }
        return dueDate.formatted(.dateTime.month(.abbreviated).day())
    }
}

/// Splits tasks into the three sections the app shows.
struct TaskBuckets {
    var today: [TaskItem] = []
    var upcoming: [TaskItem] = []
    var completed: [TaskItem] = []
    /// Soft-deleted tasks, newest first. Never shown outside Recently Deleted.
    var deleted: [TaskItem] = []

    init(_ tasks: [TaskItem]) {
        for task in tasks {
            if task.isDeleted { deleted.append(task) }
            else if task.isCompleted { completed.append(task) }
            else if task.isForToday { today.append(task) }
            else { upcoming.append(task) }
        }
        today.sort { ($0.sortIndex, $0.createdAt) < ($1.sortIndex, $1.createdAt) }
        upcoming.sort {
            ($0.dueDate ?? .distantFuture, $0.sortIndex) < ($1.dueDate ?? .distantFuture, $1.sortIndex)
        }
        completed.sort { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        deleted.sort { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    var pending: [TaskItem] { today + upcoming }

    var completedToday: [TaskItem] {
        completed.filter { $0.completedAt.map(Calendar.current.isDateInToday) ?? false }
    }
}
