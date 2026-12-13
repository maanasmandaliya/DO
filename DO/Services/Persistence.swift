import Foundation
import SwiftData

/// One SwiftData container for the whole app, stored in the App Group so the
/// store survives in a location both the app and its extensions can reach.
enum Persistence {
    static let container: ModelContainer = {
        let schema = Schema([TaskItem.self, Habit.self, TaskCategory.self])
        do {
            let config = ModelConfiguration(schema: schema, url: SharedStorage.storeURL)
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            assertionFailure("Falling back to an in-memory store: \(error)")
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try! ModelContainer(for: schema, configurations: config)
        }
    }()

    @MainActor static var context: ModelContext { container.mainContext }
}
