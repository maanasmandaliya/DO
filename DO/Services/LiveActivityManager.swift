import ActivityKit
import Foundation
import Observation

/// Owns the DO Live Activity: start, end, restart and keeping it in sync with tasks.
@MainActor
@Observable
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    enum Status: Equatable {
        case off
        case running
        case disabledBySystem
    }

    private(set) var status: Status = .off
    private(set) var lastError: String?

    /// Start the Live Activity automatically whenever the app opens and none is running.
    var autoStart: Bool {
        didSet { SharedStorage.defaults.set(autoStart, forKey: Keys.autoStart) }
    }

    private enum Keys {
        static let autoStart = "liveActivity.autoStart"
    }

    private var syncTask: Task<Void, Never>?
    private var observedIDs = Set<String>()

    private init() {
        autoStart = SharedStorage.defaults.object(forKey: Keys.autoStart) as? Bool ?? true
        refreshStatus()
    }

    private var activities: [Activity<DOActivityAttributes>] {
        Activity<DOActivityAttributes>.activities.filter {
            $0.activityState == .active || $0.activityState == .stale
        }
    }

    var isRunning: Bool { status == .running }

    // MARK: Lifecycle

    func start() {
        lastError = nil
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            status = .disabledBySystem
            lastError = "Live Activities are turned off for DO in Settings."
            return
        }
        if !activities.isEmpty {
            Task { await sync() }
            return
        }
        do {
            let content = ActivityContent(state: makeState(), staleDate: nil, relevanceScore: 100)
            let activity = try Activity.request(attributes: DOActivityAttributes(), content: content, pushType: nil)
            observe(activity)
            status = .running
        } catch {
            lastError = error.localizedDescription
            refreshStatus()
        }
    }

    func end() async {
        let final = ActivityContent(state: makeState(), staleDate: nil)
        for activity in Activity<DOActivityAttributes>.activities {
            await activity.end(final, dismissalPolicy: .immediate)
        }
        status = .off
    }

    func restart() async {
        await end()
        start()
    }

    /// Called when the app becomes active: reconnect to running activities and
    /// auto-start if the user wants a persistent Lock Screen list.
    func appBecameActive() {
        refreshStatus()
        activities.forEach(observe)
        if autoStart && activities.isEmpty && ActivityAuthorizationInfo().areActivitiesEnabled {
            start()
        } else {
            Task { await sync() }
        }
    }

    // MARK: Updates

    /// Coalesces bursts of edits (e.g. a drag reorder) into one update.
    func scheduleSync() {
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            await self?.sync()
        }
    }

    func sync() async {
        let running = activities
        guard !running.isEmpty else { return }
        let content = ActivityContent(state: makeState(), staleDate: nil, relevanceScore: 100)
        for activity in running {
            await activity.update(content)
        }
    }

    func makeState(appearance: LiveActivityAppearance = AppearanceStore.load()) -> DOActivityAttributes.ContentState {
        let repository = TaskRepository.shared
        let categories = repository.categories()
        // A category deleted in the app falls back to every task.
        let filter = appearance.categoryFilter.flatMap { id in categories.first { $0.id.uuidString == id } }
        let buckets = filter.map { category in
            TaskBuckets(repository.allTasks().filter { $0.categoryID == category.id })
        } ?? repository.buckets
        let limit = appearance.effectiveTaskLimit

        // Dots only help tell categories apart when more than one is on screen.
        var colors: [UUID: Int] = [:]
        if filter == nil && appearance.showCategoryColors {
            for category in categories { colors[category.id] = category.colorHex }
        }
        func snapshot(_ task: TaskItem) -> ActivityTask {
            var item = Self.snapshot(task)
            item.categoryHex = task.categoryID.flatMap { colors[$0] }
            return item
        }

        var tasks = buckets.pending.prefix(limit).map(snapshot)
        if appearance.showCompleted, tasks.count < limit {
            tasks += buckets.completedToday.prefix(limit - tasks.count).map(snapshot)
        }

        // Pick a fresh quote each time the list empties, then keep it steady so it
        // doesn't change on every unrelated update.
        if tasks.isEmpty {
            if emptyQuote == nil { emptyQuote = DOQuotes.random(excluding: lastQuote) }
        } else if let quote = emptyQuote {
            lastQuote = quote
            emptyQuote = nil
        }

        return DOActivityAttributes.ContentState(
            tasks: tasks,
            pendingCount: buckets.pending.count,
            completedTodayCount: buckets.completedToday.count,
            appearance: appearance,
            updatedAt: .now,
            quote: emptyQuote
        )
    }

    // Ignored by observation: makeState runs during view updates (Studio preview).
    @ObservationIgnored private var emptyQuote: String?
    @ObservationIgnored private var lastQuote: String?

    private static func snapshot(_ task: TaskItem) -> ActivityTask {
        ActivityTask(
            id: task.id.uuidString,
            title: String(task.title.prefix(48)),
            isDone: task.isCompleted,
            dueLabel: task.isCompleted ? nil : task.dueLabel,
            isOverdue: task.isOverdue
        )
    }

    // MARK: Status

    func refreshStatus() {
        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            status = .disabledBySystem
        } else {
            status = activities.isEmpty ? .off : .running
        }
    }

    private func observe(_ activity: Activity<DOActivityAttributes>) {
        guard observedIDs.insert(activity.id).inserted else { return }
        Task { [weak self] in
            for await _ in activity.activityStateUpdates {
                self?.refreshStatus()
            }
        }
    }
}
