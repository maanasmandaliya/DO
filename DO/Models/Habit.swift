import Foundation
import SwiftData

/// A repeating habit checked off once per scheduled day.
@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    /// SF Symbol shown in the habit's badge.
    var symbol: String = "leaf.fill"
    /// 0xRRGGBB accent for the habit.
    var colorHex: Int = 0x2EC5C9
    /// Scheduled weekdays as a bitmask: bit 0 = Sunday … bit 6 = Saturday.
    var weekdays: Int = Habit.everyDay
    var createdAt: Date = Date()
    var sortIndex: Double = 0
    /// Start-of-day dates on which the habit was done.
    var completions: [Date] = []
    /// The `TaskCategory` this habit belongs to, if any. Habits share categories with tasks.
    var categoryID: UUID?

    static let everyDay = 0b111_1111

    init(name: String, symbol: String = "leaf.fill", colorHex: Int = 0x2EC5C9,
         weekdays: Int = Habit.everyDay, sortIndex: Double = 0, categoryID: UUID? = nil) {
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.weekdays = weekdays
        self.sortIndex = sortIndex
        self.categoryID = categoryID
    }
}

extension Habit {
    private static var calendar: Calendar { .current }

    func isScheduled(on date: Date) -> Bool {
        let weekday = Self.calendar.component(.weekday, from: date) // 1 = Sunday
        return weekdays & (1 << (weekday - 1)) != 0
    }

    func isDone(on date: Date) -> Bool {
        completions.contains { Self.calendar.isDate($0, inSameDayAs: date) }
    }

    var isScheduledToday: Bool { isScheduled(on: .now) }
    var isDoneToday: Bool { isDone(on: .now) }

    /// Consecutive scheduled days done, counting back from today. An
    /// unfinished today doesn't break the streak until the day is over.
    var currentStreak: Int {
        let calendar = Self.calendar
        var day = calendar.startOfDay(for: .now)
        if !isDone(on: day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        let doneDays = Set(completions.map { calendar.startOfDay(for: $0) })
        let earliest = doneDays.min() ?? day
        var streak = 0
        while day >= earliest {
            if doneDays.contains(day) {
                streak += 1
            } else if isScheduled(on: day) {
                break
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    /// Longest run of scheduled days done, ever.
    var bestStreak: Int {
        let calendar = Self.calendar
        let doneDays = Set(completions.map { calendar.startOfDay(for: $0) })
        guard var day = doneDays.min() else { return 0 }
        let today = calendar.startOfDay(for: .now)
        var best = 0, run = 0
        while day <= today {
            if doneDays.contains(day) {
                run += 1
                best = max(best, run)
            } else if isScheduled(on: day), day < today {
                run = 0
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return best
    }

    /// Short description of the schedule ("Every day", "Weekdays", "Mon, Wed, Fri").
    var scheduleLabel: String {
        switch weekdays {
        case Habit.everyDay: return "Every day"
        case 0b011_1110: return "Weekdays"
        case 0b100_0001: return "Weekends"
        default:
            let symbols = Self.calendar.shortWeekdaySymbols
            return (0..<7).filter { weekdays & (1 << $0) != 0 }.map { symbols[$0] }.joined(separator: ", ")
        }
    }
}

/// Choices offered by the habit editor.
enum HabitStyle {
    static let colors: [Int] = [0x2EC5C9, 0x4D5BFF, 0x9B6BFF, 0xFF6FA5, 0xFF7A59, 0xFFB340, 0x34C77B, 0x5AA9FF]

    static let symbols: [String] = [
        "leaf.fill", "drop.fill", "figure.walk", "figure.run", "dumbbell.fill", "bicycle",
        "book.fill", "pencil.and.scribble", "brain.head.profile", "moon.zzz.fill", "sun.max.fill", "heart.fill",
        "fork.knife", "cup.and.saucer.fill", "pills.fill", "music.note", "paintbrush.fill", "dollarsign.circle.fill",
        "iphone.slash", "bed.double.fill", "sparkles", "flame.fill", "checkmark.seal.fill", "star.fill",
    ]

    /// One-tap starters shown when there are no habits yet.
    static let suggestions: [(name: String, symbol: String, color: Int)] = [
        ("Drink water", "drop.fill", 0x5AA9FF),
        ("Walk 20 min", "figure.walk", 0x34C77B),
        ("Read 10 pages", "book.fill", 0xFF7A59),
        ("Meditate", "brain.head.profile", 0x9B6BFF),
    ]
}
