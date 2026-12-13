import AppIntents
import Foundation

/// Toggles a task straight from the Lock Screen or Dynamic Island.
///
/// It's compiled into both targets because the widget's `Button(intent:)` needs the
/// type. As a `LiveActivityIntent` it always *runs* in the app's process, so the
/// real work only exists in the app build.
struct ToggleTaskIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Toggle Task"
    static var description = IntentDescription("Marks a DO task as done or not done.")
    static var isDiscoverable: Bool = false

    @Parameter(title: "Task ID")
    var taskID: String

    init() {}

    init(taskID: String) {
        self.taskID = taskID
    }

    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        await TaskIntentBridge.toggle(taskID: taskID)
        #endif
        return .result()
    }
}
