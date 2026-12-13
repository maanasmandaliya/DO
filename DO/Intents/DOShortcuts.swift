import AppIntents

/// Shortcuts that appear automatically in the Shortcuts app, Spotlight and Siri,
/// and can be picked in Settings → Action Button → Shortcut.
struct DOShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Add a task in \(.applicationName)",
                "New \(.applicationName) task",
                "Add to \(.applicationName)",
            ],
            shortTitle: "Add Task",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Add a \(\.$category) task in \(.applicationName)",
                "Add to \(\.$category) in \(.applicationName)",
            ],
            shortTitle: "Add to Category",
            systemImageName: "folder.badge.plus"
        )
        AppShortcut(
            intent: OpenQuickAddIntent(),
            phrases: [
                "Quick add in \(.applicationName)",
                "Quick add to \(\.$category) in \(.applicationName)",
            ],
            shortTitle: "Quick Add",
            systemImageName: "square.and.pencil"
        )
        AppShortcut(
            intent: CompleteNextTaskIntent(),
            phrases: [
                "Complete my next \(.applicationName) task",
                "Check off next task in \(.applicationName)",
                "Complete my next \(\.$category) task in \(.applicationName)",
                "Check off next \(\.$category) task in \(.applicationName)",
            ],
            shortTitle: "Complete Next",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: PendingTasksIntent(),
            phrases: [
                "What's left in \(.applicationName)",
                "Show my \(.applicationName) tasks",
                "What's left in \(\.$category) in \(.applicationName)",
            ],
            shortTitle: "What's Left",
            systemImageName: "list.bullet"
        )
        AppShortcut(
            intent: StartLiveActivityIntent(),
            phrases: ["Show \(.applicationName) on Lock Screen"],
            shortTitle: "Show on Lock Screen",
            systemImageName: "lock.iphone"
        )
        AppShortcut(
            intent: EndLiveActivityIntent(),
            phrases: ["Hide \(.applicationName) from Lock Screen"],
            shortTitle: "Hide from Lock Screen",
            systemImageName: "lock.slash"
        )
    }

    static var shortcutTileColor: ShortcutTileColor = .navy
}
