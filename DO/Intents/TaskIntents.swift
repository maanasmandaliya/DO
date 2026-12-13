import AppIntents
import Foundation

// MARK: - Add Task (Action Button / Back Tap / Siri)

/// Adds a task without opening the app. When run from the Action Button or Back Tap,
/// iOS shows its own text prompt for the title, so capture takes one press.
struct AddTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Add Task"
    static var description = IntentDescription(
        "Quickly add a task to DO. Your Lock Screen list updates instantly.",
        categoryName: "Tasks"
    )

    @Parameter(title: "Task", requestValueDialog: IntentDialog("What do you need to do?"))
    var taskTitle: String

    @Parameter(title: "Due Date")
    var dueDate: Date?

    @Parameter(title: "Category")
    var category: CategoryEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$taskTitle) to DO") {
            \.$category
            \.$dueDate
        }
    }

    init() {}

    init(taskTitle: String, dueDate: Date? = nil, category: CategoryEntity? = nil) {
        self.taskTitle = taskTitle
        self.dueDate = dueDate
        self.category = category
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let trimmed = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $taskTitle.needsValueError("What do you need to do?")
        }
        let hasTime = dueDate.map {
            let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
            return (parts.hour ?? 0) != 0 || (parts.minute ?? 0) != 0
        } ?? false
        let categoryID = category.flatMap { TaskRepository.shared.category(id: $0.id)?.id }
        TaskRepository.shared.add(title: trimmed, dueDate: dueDate, hasDueTime: hasTime, categoryID: categoryID)
        await LiveActivityManager.shared.sync()

        let remaining = TaskRepository.shared.pending(in: categoryID).count
        if let category, categoryID != nil {
            return .result(value: trimmed, dialog: "Added “\(trimmed)” to \(category.name). \(remaining) to go there.")
        }
        return .result(value: trimmed, dialog: "Added “\(trimmed)”. \(remaining) to go.")
    }
}

// MARK: - Quick Add (opens the app's own quick-add screen)

struct OpenQuickAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Add in DO"
    static var description = IntentDescription(
        "Opens DO straight into the quick-add screen, with due date chips.",
        categoryName: "Tasks"
    )
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Category")
    var category: CategoryEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Quick add in \(\.$category)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.presentQuickAdd(categoryID: category?.id)
        return .result()
    }
}

// MARK: - Complete

struct CompleteNextTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Complete Next Task"
    static var description = IntentDescription("Checks off the task at the top of your list, or of one category.", categoryName: "Tasks")

    @Parameter(title: "Category")
    var category: CategoryEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Complete the next task in \(\.$category)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let categoryID = category?.id
        guard let task = TaskRepository.shared.completeNext(in: categoryID) else {
            if let category {
                return .result(dialog: "Nothing left in \(category.name).")
            }
            return .result(dialog: "You're all clear. Nothing left to do.")
        }
        await LiveActivityManager.shared.sync()
        let remaining = TaskRepository.shared.pending(in: categoryID).count
        if let category {
            return .result(dialog: "Done: “\(task.title)”. \(remaining) left in \(category.name).")
        }
        return .result(dialog: "Done: “\(task.title)”. \(remaining) left.")
    }
}

struct CompleteTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Complete Task"
    static var description = IntentDescription("Marks a specific task as done.", categoryName: "Tasks")

    @Parameter(title: "Task")
    var task: TaskEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Complete \(\.$task)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let item = TaskRepository.shared.task(id: task.id) else {
            return .result(dialog: "That task no longer exists.")
        }
        TaskRepository.shared.setCompleted(item, true)
        await LiveActivityManager.shared.sync()
        return .result(dialog: "Checked off “\(item.title)”.")
    }
}

// MARK: - Read

struct PendingTasksIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Pending Tasks"
    static var description = IntentDescription("Tells you what's left to do, in all tasks or one category.", categoryName: "Tasks")

    @Parameter(title: "Category")
    var category: CategoryEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Get pending tasks in \(\.$category)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<[String]> {
        let pending = TaskRepository.shared.pending(in: category?.id).map(\.title)
        let place = category.map { " in \($0.name)" } ?? ""
        let dialog: IntentDialog
        switch pending.count {
        case 0: dialog = category == nil ? "Nothing left. Enjoy your day." : "Nothing left\(place)."
        case 1: dialog = "One task left\(place): \(pending[0])."
        default: dialog = "\(pending.count) tasks left\(place). Next up: \(pending[0])."
        }
        return .result(value: pending, dialog: dialog)
    }
}

// MARK: - Live Activity control

struct StartLiveActivityIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Show Tasks on Lock Screen"
    static var description = IntentDescription("Starts the DO Live Activity.", categoryName: "Live Activity")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        LiveActivityManager.shared.start()
        if let error = LiveActivityManager.shared.lastError {
            return .result(dialog: "\(error)")
        }
        return .result(dialog: "Your tasks are on the Lock Screen.")
    }
}

struct EndLiveActivityIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Hide Tasks from Lock Screen"
    static var description = IntentDescription("Ends the DO Live Activity.", categoryName: "Live Activity")

    @MainActor
    func perform() async throws -> some IntentResult {
        await LiveActivityManager.shared.end()
        return .result()
    }
}

// MARK: - Category

struct CategoryEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var defaultQuery = CategoryEntityQuery()

    var id: UUID
    var name: String
    var symbol: String

    init(_ category: TaskCategory) {
        id = category.id
        name = category.name
        symbol = category.symbol
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct CategoryEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [CategoryEntity] {
        TaskRepository.shared.categories().filter { identifiers.contains($0.id) }.map(CategoryEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [CategoryEntity] {
        TaskRepository.shared.categories()
            .filter { $0.name.localizedCaseInsensitiveContains(string) }
            .map(CategoryEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [CategoryEntity] {
        TaskRepository.shared.categories().map(CategoryEntity.init)
    }
}

// MARK: - Entity

struct TaskEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Task"
    static var defaultQuery = TaskEntityQuery()

    var id: UUID
    var title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }
}

struct TaskEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [TaskEntity] {
        identifiers.compactMap { id in
            TaskRepository.shared.task(id: id).map { TaskEntity(id: $0.id, title: $0.title) }
        }
    }

    @MainActor
    func entities(matching string: String) async throws -> [TaskEntity] {
        TaskRepository.shared.buckets.pending
            .filter { $0.title.localizedCaseInsensitiveContains(string) }
            .map { TaskEntity(id: $0.id, title: $0.title) }
    }

    @MainActor
    func suggestedEntities() async throws -> [TaskEntity] {
        TaskRepository.shared.buckets.pending.map { TaskEntity(id: $0.id, title: $0.title) }
    }
}
