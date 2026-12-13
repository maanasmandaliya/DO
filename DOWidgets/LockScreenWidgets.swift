import SwiftUI
import WidgetKit

// Lock Screen (accessory) layouts for the To Do and Habit widgets. They share the
// Home Screen widgets' settings, so a Lock Screen widget can also be limited to a
// category or set to one habit. iOS draws them in one tint, so they rely on shape
// and weight rather than color.

// MARK: - To Do

struct TodoAccessoryView: View {
    @Environment(\.widgetFamily) private var family
    let list: TodoList

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryInline: inline
        default: rectangular
        }
    }

    /// The number of open tasks, with the list's icon above it.
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: list.count == 0 ? "checkmark" : list.symbol)
                    .font(.system(size: 13, weight: .semibold))
                if list.count > 0 {
                    Text("\(list.count)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .widgetAccentable()
        .accessibilityLabel(list.count == 0 ? "\(list.title): all done" : "\(list.title): \(list.count) to do")
    }

    /// The list name and count, then the next tasks. Tap a circle to complete one.
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: list.symbol)
                Text(list.title).lineLimit(1)
                Spacer(minLength: 2)
                Text("\(list.count)").monospacedDigit()
            }
            .font(.system(size: 13, weight: .bold))
            .widgetAccentable()

            if list.tasks.isEmpty {
                Text("All done").font(.system(size: 13)).foregroundStyle(.secondary)
            } else {
                ForEach(list.tasks.prefix(2)) { task in
                    HStack(spacing: 5) {
                        Button(intent: ToggleTaskIntent(taskID: task.id)) {
                            Image(systemName: "circle")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        Text(task.title)
                            .font(.system(size: 13))
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One line above the clock: the count and the next task.
    @ViewBuilder
    private var inline: some View {
        if let next = list.tasks.first {
            Label("\(list.count) · \(next.title)", systemImage: "checklist")
        } else {
            Label("\(list.title): all done", systemImage: "checkmark.circle")
        }
    }
}

// MARK: - Habit

struct HabitAccessoryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    private var today: Date { Calendar.current.startOfDay(for: entry.date) }

    var body: some View {
        if let habit = entry.habit {
            switch family {
            case .accessoryCircular: circular(habit)
            case .accessoryInline: inline(habit)
            default: rectangular(habit)
            }
        } else {
            switch family {
            case .accessoryInline: Label("No habits yet", systemImage: "flame")
            default:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "flame").font(.title3)
                }
            }
        }
    }

    private func doneToday(_ habit: WidgetSnapshot.Habit) -> Bool {
        habit.completionSet.contains(today)
    }

    /// A ring of progress over the chosen time range, with the habit's icon inside.
    /// The icon turns into a check once today is done.
    private func circular(_ habit: WidgetSnapshot.Habit) -> some View {
        let stats = DayGrid.stats(of: habit, range: entry.range, today: today)
        return Gauge(value: stats.progress) {
            Text(habit.name)
        } currentValueLabel: {
            Image(systemName: doneToday(habit) ? "checkmark" : habit.symbol)
                .font(.system(size: 16, weight: .semibold))
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel("\(habit.name), \(doneToday(habit) ? "done today" : "not done today"), \(habit.streak) day streak")
    }

    /// The habit name and streak, then this week as seven dots.
    private func rectangular(_ habit: WidgetSnapshot.Habit) -> some View {
        let done = habit.completionSet
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: habit.symbol)
                Text(habit.name).lineLimit(1)
                Spacer(minLength: 2)
                Image(systemName: "flame.fill")
                Text("\(habit.streak)").monospacedDigit()
            }
            .font(.system(size: 13, weight: .bold))
            .widgetAccentable()

            HStack(spacing: 0) {
                ForEach(DayGrid.currentWeek(containing: today), id: \.self) { day in
                    VStack(spacing: 2) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 9, weight: day == today ? .heavy : .medium))
                            .foregroundStyle(day == today ? .primary : .secondary)
                        dot(DayGrid.state(of: habit, on: day, today: today, done: done))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Filled when done, outlined when due, faint on rest days and in the future.
    @ViewBuilder
    private func dot(_ state: DayState) -> some View {
        switch state {
        case .done:
            Circle().frame(width: 12, height: 12).widgetAccentable()
        case .today, .missed:
            Circle().strokeBorder(lineWidth: 1.5).frame(width: 12, height: 12)
        case .rest, .future:
            Circle().strokeBorder(lineWidth: 1).frame(width: 12, height: 12).opacity(0.35)
        }
    }

    /// One line above the clock: done or not, the habit, and the streak.
    private func inline(_ habit: WidgetSnapshot.Habit) -> some View {
        Label("\(habit.name) · \(habit.streak) day streak",
              systemImage: doneToday(habit) ? "checkmark.circle.fill" : "circle")
    }
}
