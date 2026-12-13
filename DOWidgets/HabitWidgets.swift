import SwiftUI
import WidgetKit

// MARK: - Widget

/// One habit per widget. Long-press › Edit Widget to choose a category, the habit, and whether
/// it shows a week, a month or a year. Add several to track several habits.
struct HabitWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DOHabitWidget", intent: HabitWidgetIntent.self, provider: HabitProvider()) { entry in
            HabitWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetStyle.background }
                .widgetURL(DOLink.habits)
        }
        .configurationDisplayName("Habit")
        .description("One habit's streak over a week, month or year. Edit the widget to pick a category, the habit and the time range.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Timeline

struct HabitEntry: TimelineEntry {
    let date: Date
    let habit: WidgetSnapshot.Habit?
    let range: HabitRange
    /// The habit's category, shown on the large widget.
    var category: WidgetSnapshot.Category? = nil
    /// The category the widget is limited to, for the empty state.
    var filterName: String? = nil
}

struct HabitProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        HabitEntry(date: .now, habit: WidgetSnapshot.sample.habits.first, range: .month)
    }

    func snapshot(for configuration: HabitWidgetIntent, in context: Context) async -> HabitEntry {
        let entry = entry(for: configuration, at: .now)
        if entry.habit == nil, context.isPreview {
            return HabitEntry(date: .now, habit: WidgetSnapshot.sample.habits.first, range: configuration.range)
        }
        return entry
    }

    func timeline(for configuration: HabitWidgetIntent, in context: Context) async -> Timeline<HabitEntry> {
        // A second entry at midnight moves "today" along even if the app isn't opened.
        Timeline(entries: [entry(for: configuration, at: .now),
                           entry(for: configuration, at: WidgetStyle.nextMidnight)],
                 policy: .atEnd)
    }

    private func entry(for configuration: HabitWidgetIntent, at date: Date) -> HabitEntry {
        let snapshot = WidgetSnapshot.load()
        let filterID = configuration.category?.id
        let filter = snapshot.categories.first { $0.id == filterID }
        let habit = resolve(configuration, in: snapshot)
        return HabitEntry(date: date, habit: habit, range: configuration.range,
                          category: snapshot.categories.first { $0.id == habit?.categoryID },
                          filterName: filter?.name)
    }

    /// The chosen habit if it's in the chosen category; otherwise (none chosen, deleted,
    /// or moved to another category) the first habit in that category.
    private func resolve(_ configuration: HabitWidgetIntent, in snapshot: WidgetSnapshot) -> WidgetSnapshot.Habit? {
        var candidates = snapshot.habits(in: configuration.category?.id)
        // A category that no longer exists falls back to every habit.
        if let id = configuration.category?.id, id != HabitCategoryEntity.allID,
           !snapshot.categories.contains(where: { $0.id == id }) {
            candidates = snapshot.habits
        }
        if let id = configuration.habit?.id, let match = candidates.first(where: { $0.id == id }) { return match }
        return candidates.first
    }
}

// MARK: - Views

struct HabitWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    private var today: Date { Calendar.current.startOfDay(for: entry.date) }

    var body: some View {
        if [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(family) {
            HabitAccessoryView(entry: entry)
        } else if let habit = entry.habit {
            let stats = DayGrid.stats(of: habit, range: entry.range, today: today)
            switch entry.range {
            case .week: week(habit, stats)
            case .month: month(habit, stats)
            case .year: year(habit, stats)
            }
        } else {
            NoHabitsView(categoryName: entry.filterName)
        }
    }

    // MARK: Week: seven squares, Sunday to Saturday.

    @ViewBuilder
    private func week(_ habit: WidgetSnapshot.Habit, _ stats: DayGrid.Stats) -> some View {
        let small = family == .systemSmall
        let large = family == .systemLarge
        VStack(alignment: .leading, spacing: 0) {
            HabitHeader(habit: habit, compact: small)
            if large {
                StreakHero(streak: habit.streak).padding(.top, 18)
            }
            Spacer(minLength: 8)
            WeekStrip(habit: habit, today: today,
                      cell: small ? 13 : (large ? 36 : 32), gap: small ? 3.5 : 8,
                      showsDates: large)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 8)
            StatsFooter(stats: stats, unit: "this week", showsBar: large)
        }
    }

    // MARK: Month: this month as a block of squares, one per day.

    @ViewBuilder
    private func month(_ habit: WidgetSnapshot.Habit, _ stats: DayGrid.Stats) -> some View {
        let monthName = entry.date.formatted(.dateTime.month(.wide))
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 8) {
                HabitHeader(habit: habit, compact: true)
                MonthBlock(habit: habit, today: today)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        case .systemMedium:
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 0) {
                    HabitHeader(habit: habit, compact: true, showsStreak: false)
                    Spacer(minLength: 4)
                    StreakHero(streak: habit.streak)
                    Spacer(minLength: 4)
                    Text("\(monthName) · \(stats.done)/\(stats.due) days")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                MonthBlock(habit: habit, today: today)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
        default:
            VStack(alignment: .leading, spacing: 12) {
                HabitHeader(habit: habit, category: entry.category)
                Text(monthName).font(.title3.weight(.bold))
                MonthBlock(habit: habit, today: today)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                StatsFooter(stats: stats, unit: "this month", showsBar: true)
            }
        }
    }

    // MARK: Year: GitHub's contribution graph, weeks as columns.

    @ViewBuilder
    private func year(_ habit: WidgetSnapshot.Habit, _ stats: DayGrid.Stats) -> some View {
        let columns = DayGrid.year(endingOn: today)
        switch family {
        case .systemSmall:
            VStack(alignment: .leading, spacing: 8) {
                HabitHeader(habit: habit, compact: true)
                Spacer(minLength: 0)
                HeatGrid(habit: habit, columns: columns, today: today, bands: 2, gapRatio: 0.25)
                Spacer(minLength: 0)
            }
        case .systemMedium:
            VStack(alignment: .leading, spacing: 0) {
                HabitHeader(habit: habit, category: entry.category)
                Spacer(minLength: 6)
                HeatGrid(habit: habit, columns: columns, today: today, gapRatio: 0.25)
                Spacer(minLength: 6)
                YearFooter(done: stats.done)
            }
        default:
            VStack(alignment: .leading, spacing: 0) {
                HabitHeader(habit: habit, category: entry.category)
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    BigNumber(value: stats.done, label: "check-ins")
                    BigNumber(value: habit.streak, label: "day streak")
                    Spacer()
                }
                .padding(.top, 16)
                Spacer(minLength: 10)
                HeatGrid(habit: habit, columns: columns, today: today, bands: 2, gapRatio: 0.25)
                Spacer(minLength: 10)
                YearFooter(done: stats.done)
            }
        }
    }
}

// MARK: - Pieces

private struct HabitHeader: View {
    let habit: WidgetSnapshot.Habit
    var compact = false
    var showsStreak = true
    /// Shown under the name, on headers with room for it.
    var category: WidgetSnapshot.Category? = nil

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: habit.symbol)
                .font(.system(size: compact ? 10 : 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: compact ? 20 : 24, height: compact ? 20 : 24)
                .background(Circle().fill(habit.color))
                .widgetAccentable()
            VStack(alignment: .leading, spacing: 0) {
                Text(habit.name)
                    .font((compact ? Font.caption : .subheadline).weight(.semibold))
                    .lineLimit(1)
                if let category, !compact {
                    Label(category.name, systemImage: category.symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color(widgetHex: category.colorHex))
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 2)
            if showsStreak, habit.streak > 0 { StreakLabel(streak: habit.streak) }
        }
    }
}

private struct StreakHero: View {
    let streak: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(streak)")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Image(systemName: "flame.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(streak > 0 ? Color.orange : Color.secondary)
            }
            Text("day streak")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct BigNumber: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }
    }
}

/// "12 of 20 days this month", with an optional progress bar.
private struct StatsFooter: View {
    let stats: DayGrid.Stats
    let unit: String
    let showsBar: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(stats.done) of \(stats.due) days \(unit)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if showsBar {
                    Text(stats.progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                }
            }
            if showsBar {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.08))
                        Capsule().fill(WidgetStyle.accent)
                            .frame(width: max(6, geo.size.width * stats.progress))
                    }
                }
                .frame(height: 6)
            }
        }
    }
}

/// A year is mostly days before the habit existed, so show the count, not a ratio.
private struct YearFooter: View {
    let done: Int

    var body: some View {
        Text("\(done) check-in\(done == 1 ? "" : "s") in the last year")
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

/// This week's seven days with weekday letters (and dates on the large widget).
private struct WeekStrip: View {
    let habit: WidgetSnapshot.Habit
    let today: Date
    let cell: CGFloat
    let gap: CGFloat
    var showsDates = false

    var body: some View {
        let done = habit.completionSet
        HStack(spacing: gap) {
            ForEach(DayGrid.currentWeek(containing: today), id: \.self) { day in
                VStack(spacing: 5) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: cell > 20 ? 11 : 9, weight: .semibold))
                        .foregroundStyle(day == today ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                    DayCell(state: DayGrid.state(of: habit, on: day, today: today, done: done),
                            color: habit.color, size: cell)
                    if showsDates {
                        Text(day.formatted(.dateTime.day()))
                            .font(.caption2.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct MonthBlock: View {
    let habit: WidgetSnapshot.Habit
    let today: Date

    var body: some View {
        HeatGrid(habit: habit, columns: DayGrid.month(containing: today), today: today,
                 transposed: true, gapRatio: 0.24)
    }
}

private struct StreakLabel: View {
    let streak: Int

    var body: some View {
        HStack(spacing: 1) {
            Image(systemName: "flame.fill")
            Text("\(streak)").monospacedDigit()
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(.secondary)
    }
}

private struct NoHabitsView: View {
    var categoryName: String? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.grid.3x3.fill")
                .font(.system(size: 26))
                .foregroundStyle(WidgetStyle.accent)
            Text(categoryName.map { "No habits in \($0)" } ?? "No habits yet")
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("Add one in DO").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Squares

enum DayState {
    case done, today, missed, rest, future

    func fill(_ color: Color) -> Color {
        switch self {
        case .done: color
        case .today, .missed: Color.primary.opacity(0.10)
        case .rest, .future: Color.primary.opacity(0.045)
        }
    }
}

private struct DayCell: View {
    let state: DayState
    let color: Color
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(state.fill(color))
            .overlay {
                if state == .today {
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .strokeBorder(color, lineWidth: size > 20 ? 2 : 1.5)
                }
            }
            .frame(width: size, height: size)
    }
}

/// The contribution-graph grid, drawn with Canvas so a year of squares stays cheap.
/// `columns` are weeks of seven days; nil days are left blank. The grid keeps its
/// own aspect ratio and fits inside whatever space it's given.
private struct HeatGrid: View {
    let habit: WidgetSnapshot.Habit
    let columns: [[Date?]]
    let today: Date
    /// Rows are weeks instead of columns (calendar orientation).
    var transposed = false
    /// Splits a long run of weeks into stacked bands.
    var bands = 1
    var gapRatio: CGFloat = 0.25

    var body: some View {
        let done = habit.completionSet
        let color = habit.color
        let perBand = Int((Double(columns.count) / Double(bands)).rounded(.up))
        let across = transposed ? 7 : perBand
        let down = transposed ? columns.count : 7 * bands
        let bandGap: CGFloat = 1.2 // in cells
        let extraCells = transposed ? 0 : CGFloat(bands - 1) * bandGap
        let aspect = (CGFloat(across) + CGFloat(across - 1) * gapRatio)
            / (CGFloat(down) + CGFloat(down - 1) * gapRatio + extraCells)

        Canvas { context, size in
            let cell = max(1, min(size.width / (CGFloat(across) + CGFloat(across - 1) * gapRatio),
                                  size.height / (CGFloat(down) + CGFloat(down - 1) * gapRatio + extraCells)))
            let gap = cell * gapRatio

            for (index, week) in columns.enumerated() {
                let band = index / perBand
                let column = index % perBand
                for (row, day) in week.enumerated() {
                    guard let day else { continue }
                    let x: CGFloat, y: CGFloat
                    if transposed {
                        x = CGFloat(row) * (cell + gap)
                        y = CGFloat(index) * (cell + gap)
                    } else {
                        x = CGFloat(column) * (cell + gap)
                        y = CGFloat(band * 7 + row) * (cell + gap) + CGFloat(band) * bandGap * cell
                    }
                    let rect = CGRect(x: x, y: y, width: cell, height: cell)
                    let radius = cell * 0.26
                    let state = DayGrid.state(of: habit, on: day, today: today, done: done)
                    context.fill(Path(roundedRect: rect, cornerRadius: radius, style: .continuous),
                                 with: .color(state.fill(color)))
                    if state == .today {
                        let ring = max(1, cell * 0.12)
                        context.stroke(Path(roundedRect: rect.insetBy(dx: ring / 2, dy: ring / 2),
                                            cornerRadius: radius, style: .continuous),
                                       with: .color(color), lineWidth: ring)
                    }
                }
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
    }
}

// MARK: - Dates

enum DayGrid {
    private static var calendar: Calendar { .current }

    struct Stats {
        var done: Int
        var due: Int
        var progress: Double { due == 0 ? (done > 0 ? 1 : 0) : min(1, Double(done) / Double(due)) }
    }

    static func startOfWeek(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func day(_ offset: Int, from date: Date) -> Date {
        calendar.date(byAdding: .day, value: offset, to: date) ?? date
    }

    static func currentWeek(containing today: Date) -> [Date] {
        let start = startOfWeek(today)
        return (0..<7).map { day($0, from: start) }
    }

    /// The 53 weeks ending with this one; days after today are blank.
    static func year(endingOn today: Date) -> [[Date?]] {
        let thisWeek = startOfWeek(today)
        return (0..<53).map { column in
            let weekStart = day(-(52 - column) * 7, from: thisWeek)
            return (0..<7).map { row in
                let date = day(row, from: weekStart)
                return date > today ? nil : date
            }
        }
    }

    /// Every week that touches this month; days from other months are blank.
    static func month(containing today: Date) -> [[Date?]] {
        guard let interval = calendar.dateInterval(of: .month, for: today) else { return [] }
        var weekStart = startOfWeek(interval.start)
        var weeks: [[Date?]] = []
        while weekStart < interval.end {
            weeks.append((0..<7).map { row in
                let date = day(row, from: weekStart)
                return interval.contains(date) ? date : nil
            })
            weekStart = day(7, from: weekStart)
        }
        return weeks
    }

    /// Check-ins so far in the range, against the days the habit was due.
    static func stats(of habit: WidgetSnapshot.Habit, range: HabitRange, today: Date) -> Stats {
        let days: [Date]
        switch range {
        case .week: days = currentWeek(containing: today)
        case .month: days = month(containing: today).flatMap { $0.compactMap { $0 } }
        case .year: days = year(endingOn: today).flatMap { $0.compactMap { $0 } }
        }
        let soFar = days.filter { $0 <= today }
        let done = habit.completionSet
        return Stats(done: soFar.filter { done.contains($0) }.count,
                     due: soFar.filter(habit.isScheduled).count)
    }

    static func state(of habit: WidgetSnapshot.Habit, on date: Date, today: Date, done: Set<Date>) -> DayState {
        let day = calendar.startOfDay(for: date)
        if done.contains(day) { return .done }
        if day > today { return .future }
        if day == today { return habit.isScheduled(on: day) ? .today : .rest }
        return habit.isScheduled(on: day) ? .missed : .rest
    }
}

extension WidgetSnapshot.Habit {
    var color: Color { Color(widgetHex: colorHex) }
}
