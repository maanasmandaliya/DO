import Foundation
import Observation

enum AppTab: Hashable {
    case tasks, habits, studio, shortcuts
}

/// App-wide navigation state, reachable from deep links and App Intents.
@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var selectedTab: AppTab = .tasks
    var isQuickAddPresented = false
    /// Category Quick Add starts on, when opened from a widget or shortcut.
    var quickAddCategoryID: UUID?

    func presentQuickAdd(categoryID: UUID? = nil) {
        quickAddCategoryID = categoryID
        selectedTab = .tasks
        isQuickAddPresented = true
    }

    func handle(_ url: URL) {
        guard url.scheme == DOLink.scheme else { return }
        switch url.host() {
        case "quickadd":
            let category = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first { $0.name == "category" }?.value
            presentQuickAdd(categoryID: category.flatMap(UUID.init(uuidString:)))
        case "habits": selectedTab = .habits
        case "studio": selectedTab = .studio
        case "shortcuts": selectedTab = .shortcuts
        default: selectedTab = .tasks
        }
    }
}
