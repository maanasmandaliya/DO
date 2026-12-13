import AppIntents
import Foundation

/// A habit as the widget's "Edit Widget" picker sees it.
struct HabitEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Habit"
    static var defaultQuery = HabitEntityQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct HabitEntityQuery: EntityQuery {
    /// The widget's chosen category, so the Habit list only offers habits in it.
    @IntentParameterDependency<HabitWidgetIntent>(\.$category)
    var widget

    func entities(for identifiers: [String]) async throws -> [HabitEntity] {
        WidgetSnapshot.load().habits
            .filter { identifiers.contains($0.id) }
            .map { HabitEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [HabitEntity] { inCategory() }

    /// A new widget starts on the first habit (in its category) in the app's order.
    func defaultResult() async -> HabitEntity? { inCategory().first }

    private func inCategory() -> [HabitEntity] {
        WidgetSnapshot.load().habits(in: widget?.category.id)
            .map { HabitEntity(id: $0.id, name: $0.name) }
    }
}

/// A category as the Habit widget's picker sees it. The first choice, `all`,
/// isn't a real category: it offers every habit.
struct HabitCategoryEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Category"
    static var defaultQuery = HabitCategoryEntityQuery()

    static let allID = "all"
    static let all = HabitCategoryEntity(id: allID, name: "All Habits", symbol: "square.grid.3x3.fill")

    var id: String
    var name: String
    var symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct HabitCategoryEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [HabitCategoryEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [HabitCategoryEntity] { all() }

    func defaultResult() async -> HabitCategoryEntity? { .all }

    private func all() -> [HabitCategoryEntity] {
        [.all] + WidgetSnapshot.load().categories.map {
            HabitCategoryEntity(id: $0.id, name: $0.name, symbol: $0.symbol)
        }
    }
}

extension WidgetSnapshot {
    /// Habits in a category, in the app's order. `nil` or "all" means every habit.
    func habits(in categoryID: String?) -> [Habit] {
        guard let categoryID, categoryID != HabitCategoryEntity.allID else { return habits }
        return habits.filter { $0.categoryID == categoryID }
    }
}

/// How much history a habit widget shows.
enum HabitRange: String, AppEnum {
    case week, month, year

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Time Range"
    static var caseDisplayRepresentations: [HabitRange: DisplayRepresentation] = [
        .week: "Week",
        .month: "Month",
        .year: "Year",
    ]
}

/// "Edit Widget" settings: which category to pick from, which habit, and over what span of time.
struct HabitWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Habit"
    static var description = IntentDescription("Choose a category, a habit in it, and how much time to show.")
    static var isDiscoverable: Bool = false

    @Parameter(title: "Category")
    var category: HabitCategoryEntity?

    @Parameter(title: "Habit")
    var habit: HabitEntity?

    @Parameter(title: "Time Range", default: .month)
    var range: HabitRange

    init() {}

    init(category: HabitCategoryEntity? = nil, habit: HabitEntity?, range: HabitRange) {
        self.category = category
        self.habit = habit
        self.range = range
    }
}
