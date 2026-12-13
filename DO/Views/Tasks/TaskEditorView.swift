import SwiftUI
import SwiftData

struct TaskEditorView: View {
    @Bindable var task: TaskItem
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @FocusState private var titleFocused: Bool
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]
    @State private var creatingCategory = false

    private var repository: TaskRepository { .shared }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task", text: $task.title, axis: .vertical)
                        .font(DO.display(22, weight: .semibold))
                        .focused($titleFocused)
                    TextField("Notes", text: $task.notes, axis: .vertical)
                        .lineLimit(2...6)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Menu {
                        Picker("Category", selection: $task.categoryID) {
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
                            if let category = categories.first(where: { $0.id == task.categoryID }) {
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

                Section("Schedule") {
                    Toggle(isOn: hasDueDate.animation()) {
                        Label("Due date", systemImage: "calendar")
                    }
                    .tint(DO.switchTint)
                    if task.dueDate != nil {
                        DatePicker(
                            "Date",
                            selection: dueDateBinding,
                            displayedComponents: task.hasDueTime ? [.date, .hourAndMinute] : [.date]
                        )
                        Toggle(isOn: $task.hasDueTime.animation()) {
                            Label("Time", systemImage: "clock")
                        }
                        .tint(DO.switchTint)
                    }
                }

                Section {
                    Toggle(isOn: hasReminder.animation()) {
                        Label("Remind me", systemImage: "bell")
                    }
                    .tint(DO.switchTint)
                    if task.reminderDate != nil {
                        DatePicker("Alert", selection: reminderBinding, in: Date.now...)
                    }
                } footer: {
                    Text("Reminders are delivered as notifications, even when DO is closed.")
                }

                Section {
                    Button(task.isCompleted ? "Mark as Not Done" : "Mark as Done",
                           systemImage: task.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle") {
                        repository.toggle(task)
                        dismiss()
                    }
                    Button("Delete Task", systemImage: "trash", role: .destructive) {
                        confirmDelete = true
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .sheet(isPresented: $creatingCategory) {
                CategoryEditorView { task.categoryID = $0.id }
            }
            .confirmationDialog("Delete this task?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    repository.delete(task)
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onDisappear {
            guard !task.isDeleted, task.modelContext != nil else { return }
            if task.title.trimmingCharacters(in: .whitespaces).isEmpty {
                task.title = "Untitled"
            }
            repository.didEdit(task)
        }
    }

    // MARK: Bindings

    private var hasDueDate: Binding<Bool> {
        Binding(
            get: { task.dueDate != nil },
            set: { task.dueDate = $0 ? Calendar.current.startOfDay(for: .now) : nil
                   if !$0 { task.hasDueTime = false } }
        )
    }

    private var dueDateBinding: Binding<Date> {
        Binding(get: { task.dueDate ?? .now }, set: { task.dueDate = $0 })
    }

    private var hasReminder: Binding<Bool> {
        Binding(
            get: { task.reminderDate != nil },
            set: { enabled in
                if enabled {
                    task.reminderDate = defaultReminderDate
                    Task { _ = await NotificationService.requestAuthorizationIfNeeded() }
                } else {
                    task.reminderDate = nil
                }
            }
        )
    }

    private var reminderBinding: Binding<Date> {
        Binding(get: { task.reminderDate ?? defaultReminderDate }, set: { task.reminderDate = $0 })
    }

    private var defaultReminderDate: Date {
        if let due = task.dueDate, task.hasDueTime, due > .now {
            return due.addingTimeInterval(-15 * 60)
        }
        return Calendar.current.date(byAdding: .hour, value: 1, to: .now) ?? .now
    }
}
