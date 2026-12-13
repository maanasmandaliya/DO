import AppIntents
import Foundation

/// A task category as the To Do widget's "Edit Widget" picker sees it.
/// The first choice, `all`, isn't a real category: it shows every task.
struct TaskCategoryEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var defaultQuery = TaskCategoryEntityQuery()

    static let allID = "all"
    static let all = TaskCategoryEntity(id: allID, name: "All Tasks", symbol: "tray.full")

    var id: String
    var name: String
    var symbol: String

    var isAll: Bool { id == Self.allID }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct TaskCategoryEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TaskCategoryEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [TaskCategoryEntity] { all() }

    func defaultResult() async -> TaskCategoryEntity? { .all }

    private func all() -> [TaskCategoryEntity] {
        [.all] + WidgetSnapshot.load().categories.map {
            TaskCategoryEntity(id: $0.id, name: $0.name, symbol: $0.symbol)
        }
    }
}

/// "Edit Widget" settings for the To Do widget.
struct TodoWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "To Do"
    static var description = IntentDescription("Show all your tasks, or just one category.")
    static var isDiscoverable: Bool = false

    @Parameter(title: "Category")
    var category: TaskCategoryEntity?

    init() {}

    init(category: TaskCategoryEntity?) {
        self.category = category
    }
}
