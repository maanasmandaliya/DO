import ActivityKit
import Foundation

/// A lightweight snapshot of a task for the Live Activity payload.
struct ActivityTask: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var title: String
    var isDone: Bool
    /// Pre-formatted by the app ("9:30", "Tomorrow") to keep the payload tiny.
    var dueLabel: String? = nil
    var isOverdue: Bool = false
    /// 0xRRGGBB of the task's category, when category colors are shown.
    var categoryHex: Int? = nil
}

struct DOActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        /// Tasks to draw, already trimmed to what fits on screen.
        var tasks: [ActivityTask]
        var pendingCount: Int
        var completedTodayCount: Int
        var appearance: LiveActivityAppearance
        var updatedAt: Date
        /// A short positive line shown when there are no tasks. Optional so states
        /// from older builds still decode.
        var quote: String? = nil

        /// Progress of today's work: completed today vs. completed today + still pending.
        var progress: Double {
            let total = pendingCount + completedTodayCount
            return total == 0 ? 1 : Double(completedTodayCount) / Double(total)
        }

        var hiddenPendingCount: Int {
            max(0, pendingCount - tasks.filter { !$0.isDone }.count)
        }

        static let placeholder = ContentState(
            tasks: [
                ActivityTask(id: "1", title: "Morning run", isDone: true),
                ActivityTask(id: "2", title: "Reply to design feedback", isDone: false, dueLabel: "11:00"),
                ActivityTask(id: "3", title: "Buy oat milk", isDone: false),
                ActivityTask(id: "4", title: "Book dentist", isDone: false),
            ],
            pendingCount: 3,
            completedTodayCount: 1,
            appearance: .default,
            updatedAt: .now
        )
    }

    var name: String = "DO"
}
