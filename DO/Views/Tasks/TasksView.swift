import SwiftUI
import SwiftData

/// What the Tasks list is showing.
enum TaskFilter: String, CaseIterable, Identifiable {
    case remaining, completed, deleted
    var id: Self { self }

    var title: String {
        switch self {
        case .remaining: "Remaining"
        case .completed: "Completed"
        case .deleted: "Deleted"
        }
    }

    var systemImage: String {
        switch self {
        case .remaining: "circle"
        case .completed: "checkmark.circle"
        case .deleted: "trash"
        }
    }
}

struct TasksView: View {
    @Query private var tasks: [TaskItem]
    @State private var editing: TaskItem?
    @State private var filter: TaskFilter = .remaining
    @State private var confirmEmptyDeleted = false
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]
    /// Category the list is narrowed to; empty means all tasks.
    @AppStorage("tasks.categoryFilter") private var categoryFilter = ""
    /// Remaining tasks in one section per category instead of Today / Upcoming.
    @AppStorage("tasks.groupByCategory") private var groupByCategory = false
    @State private var creatingCategory = false
    @State private var editingCategory: TaskCategory?

    private var selectedCategory: TaskCategory? {
        categories.first { $0.id.uuidString == categoryFilter }
    }

    private var categoryByID: [UUID: TaskCategory] {
        Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })
    }

    private var repository: TaskRepository { .shared }

    var body: some View {
        let allBuckets = TaskBuckets(tasks)
        let selected = selectedCategory
        let buckets = selected.map { category in TaskBuckets(tasks.filter { $0.categoryID == category.id }) } ?? allBuckets

        NavigationStack {
            List {
                HomeHeader(buckets: allBuckets)
                    .floatingListRow(top: 8, bottom: 8)

                TaskFilterBar(selection: $filter, counts: [
                    .remaining: buckets.pending.count,
                    .completed: buckets.completed.count,
                    .deleted: buckets.deleted.count,
                ])
                .floatingListRow(top: 4, bottom: 6)

                CategoryBar(categories: categories, selection: $categoryFilter,
                            groupByCategory: $groupByCategory,
                            onNew: { creatingCategory = true },
                            onEdit: { editingCategory = $0 })
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 10, trailing: 0))

                switch filter {
                case .remaining: remainingContent(buckets)
                case .completed: completedContent(buckets)
                case .deleted: deletedContent(buckets)
                }

                Color.clear.frame(height: 24).floatingListRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background { AmbientBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .animation(.snappy(duration: 0.35), value: tasks.map(\.isCompleted))
            .animation(.snappy(duration: 0.35), value: tasks.map(\.isDeleted))
            .animation(.snappy(duration: 0.35), value: tasks.count)
            .animation(.snappy(duration: 0.3), value: filter)
            .scrollDismissesKeyboard(.interactively)
            .animation(.snappy(duration: 0.3), value: categoryFilter)
            .animation(.snappy(duration: 0.3), value: groupByCategory)
            .animation(.snappy(duration: 0.35), value: tasks.map(\.categoryID))
            .sheet(item: $editing) { task in
                TaskEditorView(task: task)
            }
            .sheet(isPresented: $creatingCategory) {
                CategoryEditorView { categoryFilter = $0.id.uuidString }
            }
            .sheet(item: $editingCategory) { category in
                CategoryEditorView(category: category)
            }
        }
    }

    // MARK: Filters

    @ViewBuilder
    private func remainingContent(_ buckets: TaskBuckets) -> some View {
        if groupByCategory && selectedCategory == nil {
            groupedContent(buckets)
        } else {
            datedContent(buckets)
        }
    }

    /// One section per category, in the user's category order, then No Category.
    @ViewBuilder
    private func groupedContent(_ buckets: TaskBuckets) -> some View {
        let pending = buckets.pending
        Section {
            NewTaskRow().floatingListRow()
        }
        if pending.isEmpty {
            EmptyTasksView().floatingListRow(top: 24)
        }
        ForEach(categories) { category in
            let items = pending.filter { $0.categoryID == category.id }
            categorySection(category.name, icon: category.symbol, tint: category.color, items: items)
        }
        let known = Set(categories.map(\.id))
        categorySection("No Category", icon: "tray", tint: nil,
                        items: pending.filter { $0.categoryID.map { !known.contains($0) } ?? true })
    }

    @ViewBuilder
    private func categorySection(_ title: String, icon: String, tint: Color?, items: [TaskItem]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { task in row(task) }
                    .onMove { source, destination in
                        repository.move(items, from: source, to: destination)
                    }
            } header: {
                SectionLabel(title: title, count: items.count, systemImage: icon, tint: tint)
                    .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private func datedContent(_ buckets: TaskBuckets) -> some View {
        // Today, led by the inline "New task" row so new tasks are added
        // right above the most recent one.
        Section {
            NewTaskRow(categoryID: selectedCategory?.id,
                       placeholder: selectedCategory.map { "New task in \($0.name)" } ?? "New task")
                .floatingListRow()
            ForEach(buckets.today) { task in
                row(task)
            }
            .onMove { source, destination in
                repository.move(buckets.today, from: source, to: destination)
            }
        } header: {
            if !buckets.today.isEmpty {
                SectionLabel(title: "Today", count: buckets.today.count, systemImage: "sun.max")
                    .padding(.horizontal, 4)
            }
        }

        if buckets.pending.isEmpty {
            EmptyTasksView()
                .floatingListRow(top: 24)
        }

        section("Upcoming", icon: "calendar", items: buckets.upcoming, movable: true)
    }

    @ViewBuilder
    private func completedContent(_ buckets: TaskBuckets) -> some View {
        if buckets.completed.isEmpty {
            FilterEmptyView(systemImage: "checkmark.seal",
                            title: "Nothing completed yet",
                            message: "Tasks you finish will collect here.")
                .floatingListRow(top: 16)
        } else {
            Section {
                ForEach(buckets.completed) { task in
                    row(task)
                }
            } header: {
                HStack {
                    SectionLabel(title: "Completed", count: buckets.completed.count, systemImage: "checkmark.seal")
                    Spacer()
                    Button("Clear", role: .destructive) {
                        withAnimation(.snappy) { repository.deleteCompleted() }
                    }
                    .font(.footnote.weight(.semibold))
                }
                .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private func deletedContent(_ buckets: TaskBuckets) -> some View {
        if buckets.deleted.isEmpty {
            FilterEmptyView(systemImage: "trash",
                            title: "Nothing deleted",
                            message: "Deleted tasks stay here for 30 days, so you can bring them back.")
                .floatingListRow(top: 16)
        } else {
            Section {
                ForEach(buckets.deleted) { task in
                    deletedRow(task)
                }
            } header: {
                HStack {
                    SectionLabel(title: "Recently Deleted", count: buckets.deleted.count, systemImage: "trash")
                    Spacer()
                    Button("Empty", role: .destructive) { confirmEmptyDeleted = true }
                        .font(.footnote.weight(.semibold))
                        .tint(.red)
                        // A popover anchored under the button, arrow pointing up at it.
                        .popover(isPresented: $confirmEmptyDeleted,
                                 attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                            EmptyDeletedConfirmation(count: buckets.deleted.count) {
                                confirmEmptyDeleted = false
                                withAnimation { repository.emptyRecentlyDeleted() }
                            }
                            .presentationCompactAdaptation(.popover)
                        }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private func deletedRow(_ task: TaskItem) -> some View {
        TaskRow(task: task) {}
            .contentShape(Rectangle())
            .floatingListRow()
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button {
                    withAnimation(.snappy) { repository.restore(task) }
                } label: {
                    Label("Restore", systemImage: "arrow.uturn.backward")
                }
                .tint(.green)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    withAnimation(.snappy) { repository.deletePermanently(task) }
                } label: {
                    Label("Delete Forever", systemImage: "trash.slash")
                }
            }
            .contextMenu {
                Button("Restore", systemImage: "arrow.uturn.backward") {
                    withAnimation(.snappy) { repository.restore(task) }
                }
                Button("Delete Forever", systemImage: "trash.slash", role: .destructive) {
                    withAnimation(.snappy) { repository.deletePermanently(task) }
                }
            }
    }

    @ViewBuilder
    private func section(_ title: String, icon: String, items: [TaskItem], movable: Bool) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { task in
                    row(task)
                }
                .onMove { source, destination in
                    repository.move(items, from: source, to: destination)
                }
            } header: {
                SectionLabel(title: title, count: items.count, systemImage: icon)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func row(_ task: TaskItem) -> some View {
        // The label is redundant when the list is narrowed to, or grouped by, category.
        let grouped = groupByCategory && filter == .remaining
        let category = selectedCategory == nil && !grouped ? task.categoryID.flatMap { categoryByID[$0] } : nil
        return TaskRow(task: task, category: category) {
            withAnimation(.snappy) { repository.toggle(task) }
        }
        .contentShape(Rectangle())
        .onTapGesture { editing = task }
        .floatingListRow()
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                withAnimation(.snappy) { repository.toggle(task) }
            } label: {
                Label(task.isCompleted ? "Undo" : "Done",
                      systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(task.isCompleted ? .orange : .green)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation(.snappy) { repository.delete(task) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
            Button {
                editing = task
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.indigo)
        }
        .contextMenu {
            Button(task.isCompleted ? "Mark as Not Done" : "Mark as Done", systemImage: "checkmark.circle") {
                withAnimation(.snappy) { repository.toggle(task) }
            }
            Button("Edit", systemImage: "pencil") { editing = task }
            if !categories.isEmpty {
                Picker(selection: Binding(get: { task.categoryID },
                                          set: { id in withAnimation(.snappy) { repository.setCategory(task, id) } })) {
                    Label("No Category", systemImage: "tray").tag(UUID?.none)
                    ForEach(categories) { category in
                        Label(category.name, systemImage: category.symbol).tag(UUID?.some(category.id))
                    }
                } label: {
                    Label("Category", systemImage: "folder")
                }
                .pickerStyle(.menu)
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                withAnimation(.snappy) { repository.delete(task) }
            }
        }
    }
}

private struct EmptyTasksView: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(DO.accentGradient)
                .symbolEffect(.breathe, options: .repeating)
            Text("A clear mind")
                .font(DO.display(22, weight: .semibold))
            Text("Type in New task above. It'll show up on your Lock Screen and Dynamic Island.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .glassCard()
    }
}

/// Glass segmented control for switching between Remaining, Completed and Deleted.
private struct TaskFilterBar: View {
    @Binding var selection: TaskFilter
    let counts: [TaskFilter: Int]
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 4) {
            ForEach(TaskFilter.allCases) { filter in
                let isOn = filter == selection
                Button {
                    withAnimation(.snappy(duration: 0.3)) { selection = filter }
                } label: {
                    HStack(spacing: 5) {
                        Text(filter.title)
                        Text("\(counts[filter] ?? 0)")
                            .monospacedDigit()
                            .foregroundStyle(isOn ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.tertiary))
                            .contentTransition(.numericText())
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if isOn {
                            Capsule()
                                .fill(DO.accentGradient)
                                .matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                .accessibilityLabel("\(filter.title), \(counts[filter] ?? 0)")
            }
        }
        .padding(4)
        .glassEffect(.regular, in: .capsule)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct FilterEmptyView: View {
    let systemImage: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.secondary)
            Text(title)
                .font(DO.display(19, weight: .semibold))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .glassCard()
    }
}

/// Small confirmation shown under the "Empty" button in Recently Deleted.
private struct EmptyDeletedConfirmation: View {
    let count: Int
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Permanently delete \(count) \(count == 1 ? "task" : "tasks")?")
                    .font(.headline)
                Text("This can't be undone.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Button(role: .destructive, action: onConfirm) {
                Text("Delete Forever")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(.red)
            .controlSize(.large)
        }
        .padding(18)
        .frame(width: 260)
    }
}
