import SwiftUI
import SwiftData

/// The fastest way into DO: type, hit return, keep going.
struct QuickAddView: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    @State private var text = ""
    @State private var due: DueChoice = .none
    @State private var customDate = Calendar.current.date(byAdding: .hour, value: 2, to: .now) ?? .now
    @State private var addedCount = 0
    @State private var lastAdded: String?
    @State private var categoryID: UUID?
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]
    /// The Tasks list's current category filter, used as the starting category.
    @AppStorage("tasks.categoryFilter") private var listCategoryFilter = ""

    enum DueChoice: Hashable, CaseIterable {
        case none, today, tomorrow, nextWeek, custom

        var label: String {
            switch self {
            case .none: "No date"
            case .today: "Today"
            case .tomorrow: "Tomorrow"
            case .nextWeek: "Next week"
            case .custom: "Pick…"
            }
        }

        var icon: String {
            switch self {
            case .none: "tray"
            case .today: "sun.max"
            case .tomorrow: "sunrise"
            case .nextWeek: "calendar"
            case .custom: "clock"
            }
        }
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label(addedCount == 0 ? "New task" : "\(addedCount) added", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                Spacer()
                Button("Done") { close() }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.glass)
            }

            TextField("What needs doing?", text: $text)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .focused($focused)
                .submitLabel(.next)
                .onSubmit(save)
                .textInputAutocapitalization(.sentences)

            if let lastAdded {
                Label("Added “\(lastAdded)”", systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .id(lastAdded)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(DueChoice.allCases, id: \.self) { choice in
                            chip(choice)
                        }
                    }
                }
            }
            .scrollClipDisabled()

            if !categories.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    GlassEffectContainer(spacing: 8) {
                        HStack(spacing: 8) {
                            categoryChip(nil, title: "No category", symbol: "tray", color: DO.accent)
                            ForEach(categories) { category in
                                categoryChip(category.id, title: category.name, symbol: category.symbol,
                                             color: category.color)
                            }
                        }
                    }
                }
                .scrollClipDisabled()
            }

            if due == .custom {
                DatePicker("Due", selection: $customDate, in: Date.now...)
                    .datePickerStyle(.compact)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HStack {
                Text("Return adds and keeps the keyboard up.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button(action: save) {
                    Image(systemName: "arrow.up")
                        .font(.title3.weight(.bold))
                        .frame(width: 30, height: 36)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .disabled(trimmed.isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
                .accessibilityLabel("Add task")
            }
        }
        .padding(24)
        .animation(.snappy, value: due)
        .animation(.snappy, value: lastAdded)
        .presentationDetents([.height((due == .custom ? 340 : 290) + (categories.isEmpty ? 0 : 52))])
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: addedCount)
        .sensoryFeedback(.selection, trigger: due)
        .sensoryFeedback(.selection, trigger: categoryID)
        .onAppear {
            focused = true
            let start = AppRouter.shared.quickAddCategoryID ?? UUID(uuidString: listCategoryFilter)
            categoryID = categories.contains { $0.id == start } ? start : nil
            AppRouter.shared.quickAddCategoryID = nil
        }
        .onDisappear {
            // Never lose what was typed: swiping the sheet away saves it.
            if !trimmed.isEmpty { commit() }
        }
    }

    private func chip(_ choice: DueChoice) -> some View {
        let selected = due == choice
        return Button {
            due = choice
        } label: {
            Label(choice.label, systemImage: choice.icon)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(selected ? DO.onAccent : Color.primary)
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? .regular.tint(DO.accent).interactive() : .regular.interactive(), in: .capsule)
    }

    private func categoryChip(_ id: UUID?, title: String, symbol: String, color: Color) -> some View {
        let selected = categoryID == id
        return Button {
            categoryID = id
        } label: {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(selected ? (id == nil ? DO.onAccent : Color.white) : Color.primary)
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? .regular.tint(color).interactive() : .regular.interactive(), in: .capsule)
    }

    private func save() {
        guard !trimmed.isEmpty else {
            if addedCount > 0 { close() }
            return
        }
        commit()
        focused = true
    }

    private func commit() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var dueDate: Date?
        var hasTime = false
        switch due {
        case .none: break
        case .today: dueDate = today
        case .tomorrow: dueDate = calendar.date(byAdding: .day, value: 1, to: today)
        case .nextWeek: dueDate = calendar.date(byAdding: .day, value: 7, to: today)
        case .custom: dueDate = customDate; hasTime = true
        }

        let title = trimmed
        TaskRepository.shared.add(title: title, dueDate: dueDate, hasDueTime: hasTime, categoryID: categoryID)
        addedCount += 1
        lastAdded = title
        text = ""
    }

    private func close() {
        if !trimmed.isEmpty { commit() }
        dismiss()
    }
}
