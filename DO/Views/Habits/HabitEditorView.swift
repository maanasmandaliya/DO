import SwiftUI
import SwiftData

/// Creates a new habit (`habit == nil`) or edits an existing one.
struct HabitEditorView: View {
    let habit: Habit?
    /// Category a new habit starts in, e.g. the one the list is filtered to.
    var initialCategoryID: UUID? = nil

    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]
    @State private var categoryID: UUID?
    @State private var creatingCategory = false
    @State private var name = ""
    @State private var symbol = HabitStyle.symbols[0]
    @State private var colorHex = HabitStyle.colors[0]
    @State private var weekdays = Habit.everyDay
    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    private var repository: HabitRepository { .shared }
    private var color: Color { Color(hex: UInt32(colorHex)) }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && weekdays != 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: symbol)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(color)
                            .frame(width: 50, height: 50)
                            .background(color.opacity(0.16), in: .circle)
                            .contentTransition(.symbolEffect(.replace))
                        TextField("Habit name", text: $name)
                            .font(DO.display(22, weight: .semibold))
                            .focused($nameFocused)
                            .submitLabel(.done)
                    }
                }

                Section {
                    Menu {
                        Picker("Category", selection: $categoryID) {
                            Label("No Category", systemImage: "tray").tag(UUID?.none)
                            ForEach(categories) { category in
                                Label(category.name, systemImage: category.symbol).tag(UUID?.some(category.id))
                            }
                        }
                        Divider()
                        Button("New Category…", systemImage: "plus") { creatingCategory = true }
                    } label: {
                        HStack {
                            Label("Category", systemImage: "folder")
                                .foregroundStyle(.primary)
                            Spacer()
                            if let category = categories.first(where: { $0.id == categoryID }) {
                                Label(category.name, systemImage: category.symbol)
                                    .foregroundStyle(category.color)
                            } else {
                                Text("None").foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                Section("Repeat") {
                    WeekdayPicker(weekdays: $weekdays, color: color)
                    HStack {
                        presetButton("Every day", Habit.everyDay)
                        presetButton("Weekdays", 0b011_1110)
                        presetButton("Weekends", 0b100_0001)
                    }
                }

                Section("Color") {
                    HStack {
                        ForEach(HabitStyle.colors, id: \.self) { hex in
                            let isOn = hex == colorHex
                            Button {
                                withAnimation(.snappy) { colorHex = hex }
                            } label: {
                                Circle()
                                    .fill(Color(hex: UInt32(hex)))
                                    .frame(width: 28, height: 28)
                                    .padding(3)
                                    .overlay {
                                        Circle().strokeBorder(Color(hex: UInt32(hex)), lineWidth: isOn ? 2.5 : 0)
                                    }
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 10) {
                        ForEach(HabitStyle.symbols, id: \.self) { name in
                            let isOn = name == symbol
                            Button {
                                withAnimation(.snappy) { symbol = name }
                            } label: {
                                Image(systemName: name)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(isOn ? .white : .secondary)
                                    .frame(width: 42, height: 42)
                                    .background(isOn ? AnyShapeStyle(color) : AnyShapeStyle(.secondary.opacity(0.12)),
                                                in: .circle)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name)
                            .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                if let habit {
                    Section {
                        LabeledContent("Current streak", value: "\(habit.currentStreak) days")
                        LabeledContent("Best streak", value: "\(habit.bestStreak) days")
                        LabeledContent("Times done", value: "\(habit.completions.count)")
                    }
                    Section {
                        Button("Delete Habit", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                    }
                }
            }
            .navigationTitle(habit == nil ? "New Habit" : "Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .disabled(!canSave)
                }
            }
            .sheet(isPresented: $creatingCategory) {
                CategoryEditorView { categoryID = $0.id }
            }
            .alert("Delete \"\(habit?.name ?? "")\"?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) {
                    if let habit { repository.delete(habit) }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Its streak and history will be removed.")
            }
        }
        .onAppear(perform: load)
    }

    private func presetButton(_ title: String, _ mask: Int) -> some View {
        Button(title) {
            withAnimation(.snappy) { weekdays = mask }
        }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.bordered)
        .tint(weekdays == mask ? color : .secondary)
        .frame(maxWidth: .infinity)
    }

    private func load() {
        if let habit {
            name = habit.name
            symbol = habit.symbol
            colorHex = habit.colorHex
            weekdays = habit.weekdays
            categoryID = habit.categoryID
        } else {
            categoryID = initialCategoryID
            nameFocused = true
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let habit {
            habit.name = trimmed
            habit.symbol = symbol
            habit.colorHex = colorHex
            habit.weekdays = weekdays
            habit.categoryID = categoryID
            repository.didEdit(habit)
        } else {
            repository.add(name: trimmed, symbol: symbol, colorHex: colorHex, weekdays: weekdays,
                           categoryID: categoryID)
        }
        dismiss()
    }
}

/// Seven toggleable day circles, in the user's locale order.
private struct WeekdayPicker: View {
    @Binding var weekdays: Int
    let color: Color

    var body: some View {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let order = (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 }

        HStack {
            ForEach(order, id: \.self) { index in
                let isOn = weekdays & (1 << index) != 0
                Button {
                    withAnimation(.snappy) { weekdays ^= (1 << index) }
                } label: {
                    Text(symbols[index])
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(isOn ? .white : .secondary)
                        .frame(width: 36, height: 36)
                        .background(isOn ? AnyShapeStyle(color) : AnyShapeStyle(.secondary.opacity(0.12)), in: .circle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendar.weekdaySymbols[index])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
