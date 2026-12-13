import SwiftUI
import SwiftData

struct HabitsView: View {
    @Query(sort: \Habit.sortIndex) private var habits: [Habit]
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]
    /// Category the list is narrowed to; empty means all habits.
    @AppStorage("habits.categoryFilter") private var categoryFilter = ""
    /// One section per category instead of Today / Not Today.
    @AppStorage("habits.groupByCategory") private var groupByCategory = false
    @State private var editing: Habit?
    @State private var isCreating = false
    @State private var pendingDelete: Habit?
    @State private var creatingCategory = false
    @State private var editingCategory: TaskCategory?

    private var repository: HabitRepository { .shared }

    private var selectedCategory: TaskCategory? {
        categories.first { $0.id.uuidString == categoryFilter }
    }

    private var categoryByID: [UUID: TaskCategory] {
        Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
    }

    private var isGrouped: Bool { groupByCategory && selectedCategory == nil && !categories.isEmpty }

    var body: some View {
        let selected = selectedCategory
        let shown = selected.map { category in habits.filter { $0.categoryID == category.id } } ?? habits

        NavigationStack {
            List {
                HabitsHeader(habits: shown, categoryName: selected?.name)
                    .floatingListRow(top: 8, bottom: 12)

                CategoryBar(categories: categories, selection: $categoryFilter,
                            groupByCategory: $groupByCategory,
                            onNew: { creatingCategory = true },
                            onEdit: { editingCategory = $0 },
                            itemsName: "Habits",
                            defaultOrder: ("By Schedule", "sun.max"))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 10, trailing: 0))

                if isGrouped {
                    groupedContent(shown)
                } else {
                    scheduleContent(shown)
                }

                if habits.isEmpty {
                    HabitSuggestions(categoryID: selected?.id)
                        .floatingListRow(top: 20)
                }

                Color.clear.frame(height: 24).floatingListRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background { AmbientBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .animation(.snappy(duration: 0.35), value: habits.count)
            .animation(.snappy(duration: 0.3), value: categoryFilter)
            .animation(.snappy(duration: 0.3), value: groupByCategory)
            .animation(.snappy(duration: 0.35), value: habits.map(\.categoryID))
            .sheet(isPresented: $isCreating) {
                HabitEditorView(habit: nil, initialCategoryID: selected?.id)
            }
            .sheet(item: $editing) { habit in
                HabitEditorView(habit: habit)
            }
            .sheet(isPresented: $creatingCategory) {
                CategoryEditorView { categoryFilter = $0.id.uuidString }
            }
            .sheet(item: $editingCategory) { category in
                CategoryEditorView(category: category)
            }
            .alert("Delete \"\(pendingDelete?.name ?? "")\"?",
                   isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } })) {
                Button("Delete", role: .destructive) {
                    if let habit = pendingDelete {
                        withAnimation(.snappy) { repository.delete(habit) }
                    }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("Its streak and history will be removed.")
            }
        }
    }

    private var newHabitRow: some View {
        NewHabitRow(title: selectedCategory.map { "New habit in \($0.name)" } ?? "New habit") {
            isCreating = true
        }
        .floatingListRow()
    }

    /// Today's habits, then the ones not scheduled today.
    @ViewBuilder
    private func scheduleContent(_ shown: [Habit]) -> some View {
        let today = shown.filter(\.isScheduledToday)
        let other = shown.filter { !$0.isScheduledToday }

        Section {
            newHabitRow
            ForEach(today) { habit in
                card(habit)
            }
            .onMove { repository.move(today, from: $0, to: $1) }
        } header: {
            if !today.isEmpty {
                SectionLabel(title: "Today", count: today.count, systemImage: "sun.max")
                    .padding(.horizontal, 4)
            }
        }

        if !other.isEmpty {
            Section {
                ForEach(other) { habit in
                    card(habit)
                }
            } header: {
                SectionLabel(title: "Not Today", count: other.count, systemImage: "moon")
                    .padding(.horizontal, 4)
            }
        }
    }

    /// One section per category, in the user's category order, then No Category.
    /// Within each, habits due today come first.
    @ViewBuilder
    private func groupedContent(_ shown: [Habit]) -> some View {
        Section { newHabitRow }
        ForEach(categories) { category in
            categorySection(category.name, icon: category.symbol, tint: category.color,
                            items: shown.filter { $0.categoryID == category.id })
        }
        let known = Set(categories.map(\.id))
        categorySection("No Category", icon: "tray", tint: nil,
                        items: shown.filter { $0.categoryID.map { !known.contains($0) } ?? true })
    }

    @ViewBuilder
    private func categorySection(_ title: String, icon: String, tint: Color?, items: [Habit]) -> some View {
        let ordered = items.filter(\.isScheduledToday) + items.filter { !$0.isScheduledToday }
        if !ordered.isEmpty {
            Section {
                ForEach(ordered) { habit in card(habit) }
                    .onMove { repository.move(ordered, from: $0, to: $1) }
            } header: {
                SectionLabel(title: title, count: ordered.count, systemImage: icon, tint: tint)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func card(_ habit: Habit) -> some View {
        // The label is redundant when the list is narrowed to, or grouped by, category.
        let category = selectedCategory == nil && !isGrouped ? habit.categoryID.flatMap { categoryByID[$0] } : nil
        return HabitCard(habit: habit, category: category)
            .contentShape(Rectangle())
            .onTapGesture { editing = habit }
            .floatingListRow()
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) { pendingDelete = habit } label: {
                    Label("Delete", systemImage: "trash")
                }
                Button { editing = habit } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .tint(.indigo)
            }
            .contextMenu {
                Button("Edit", systemImage: "pencil") { editing = habit }
                if !categories.isEmpty {
                    Picker(selection: Binding(get: { habit.categoryID },
                                              set: { id in withAnimation(.snappy) { repository.setCategory(habit, id) } })) {
                        Label("No Category", systemImage: "tray").tag(UUID?.none)
                        ForEach(categories) { category in
                            Label(category.name, systemImage: category.symbol).tag(UUID?.some(category.id))
                        }
                    } label: {
                        Label("Category", systemImage: "folder")
                    }
                    .pickerStyle(.menu)
                }
                Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = habit }
            }
    }
}

// MARK: - Header

private struct HabitsHeader: View {
    let habits: [Habit]
    /// Shown as the subtitle's prefix when the list is narrowed to a category.
    var categoryName: String? = nil

    private var scheduled: [Habit] { habits.filter(\.isScheduledToday) }
    private var done: Int { scheduled.filter(\.isDoneToday).count }
    private var progress: Double { scheduled.isEmpty ? 0 : Double(done) / Double(scheduled.count) }
    private var bestCurrent: Int { habits.map(\.currentStreak).max() ?? 0 }

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1)
                    .foregroundStyle(.secondary)
                Text("Habits")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(DO.accentGradient)
                Text(categoryName.map { "\($0) · \(summary)" } ?? summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            Spacer()
            ZStack {
                ProgressRing(progress: progress)
                VStack(spacing: -2) {
                    Text("\(done)/\(scheduled.count)")
                        .font(DO.display(20))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("today")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 78, height: 78)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(done) of \(scheduled.count) habits done today")
        }
        .padding(20)
        .glassCard()
    }

    private var summary: String {
        if habits.isEmpty { return categoryName == nil ? "Small steps, every day" : "No habits yet" }
        if scheduled.isEmpty { return "Rest day" }
        if done == scheduled.count { return bestCurrent > 1 ? "All done · \(bestCurrent)-day streak" : "All done for today" }
        return "\(scheduled.count - done) to go today"
    }
}

// MARK: - Card

struct HabitCard: View {
    let habit: Habit
    var category: TaskCategory? = nil
    @State private var bump = 0

    private var color: Color { Color(hex: UInt32(habit.colorHex)) }
    private var repository: HabitRepository { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: habit.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 42, height: 42)
                    .background(color.opacity(0.16), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.name)
                        .font(.body.weight(.semibold))
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        let streak = habit.currentStreak
                        HStack(spacing: 2) {
                            Image(systemName: "flame.fill")
                            Text("\(streak)")
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                        .foregroundStyle(streak > 0 ? .orange : .secondary)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(streak) day streak")
                        Text(habit.scheduleLabel)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        if let category {
                            HStack(spacing: 3) {
                                Image(systemName: category.symbol)
                                Text(category.name).lineLimit(1)
                            }
                            .foregroundStyle(category.color)
                        }
                    }
                    .font(.caption.weight(.medium))
                    .labelStyle(.titleAndIcon)
                }

                Spacer(minLength: 0)

                if habit.isScheduledToday || habit.isDoneToday {
                    Button {
                        withAnimation(.snappy) { repository.toggle(habit) }
                        bump += 1
                    } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(habit.isDoneToday ? .white : color)
                            .frame(width: 44, height: 44)
                            .background {
                                Circle().fill(habit.isDoneToday ? color : color.opacity(0.14))
                            }
                            .overlay {
                                Circle().strokeBorder(color.opacity(habit.isDoneToday ? 0 : 0.5), lineWidth: 1.5)
                            }
                            .symbolEffect(.bounce, value: bump)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(habit.isDoneToday ? "Mark \(habit.name) not done today" : "Mark \(habit.name) done today")
                    .sensoryFeedback(.success, trigger: bump)
                }
            }

            WeekStrip(habit: habit, color: color)
        }
        .padding(16)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: DO.Radius.card))
        .opacity(habit.isScheduledToday ? 1 : 0.8)
    }
}

/// The last seven days, oldest first. Past days can be tapped to fix a missed check-in.
private struct WeekStrip: View {
    let habit: Habit
    let color: Color

    private var days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                let done = habit.isDone(on: day)
                let scheduled = habit.isScheduled(on: day)
                let isToday = Calendar.current.isDateInToday(day)
                Button {
                    withAnimation(.snappy) { HabitRepository.shared.toggle(habit, on: day) }
                } label: {
                    VStack(spacing: 5) {
                        Text(day, format: .dateTime.weekday(.narrow))
                            .font(.caption2.weight(isToday ? .bold : .medium))
                            .foregroundStyle(isToday ? .primary : .secondary)
                        ZStack {
                            if done {
                                Circle().fill(color)
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(.white)
                            } else if scheduled {
                                Circle().strokeBorder(color.opacity(isToday ? 0.8 : 0.35),
                                                      lineWidth: isToday ? 2 : 1.5)
                            } else {
                                Capsule().fill(.secondary.opacity(0.35)).frame(width: 8, height: 2)
                            }
                        }
                        .frame(width: 24, height: 24)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide))), \(done ? "done" : "not done")")
            }
        }
    }
}

// MARK: - Add & empty state

private struct NewHabitRow: View {
    var title = "New habit"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .overlay {
                        Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            .foregroundStyle(.secondary.opacity(0.6))
                    }
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: DO.Radius.row))
    }
}

private struct HabitSuggestions: View {
    var categoryID: UUID? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "flame")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(DO.accentGradient)
                .symbolEffect(.breathe, options: .repeating)
            Text("Build a streak")
                .font(DO.display(22, weight: .semibold))
            Text("Start with something small. Tap one to add it:")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: 8) {
                ForEach(HabitStyle.suggestions, id: \.name) { item in
                    Button {
                        withAnimation(.snappy) {
                            HabitRepository.shared.add(name: item.name, symbol: item.symbol,
                                                       colorHex: item.color, weekdays: Habit.everyDay,
                                                       categoryID: categoryID)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.symbol)
                                .foregroundStyle(Color(hex: UInt32(item.color)))
                                .frame(width: 22)
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .glassCard()
    }
}
