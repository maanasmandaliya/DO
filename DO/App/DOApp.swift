import SwiftUI
import SwiftData
import AppIntents

@main
struct DOApp: App {
    @State private var router = AppRouter.shared

    init() {
        DOShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            RootView(router: router)
                .onOpenURL { router.handle($0) }
        }
        .modelContainer(Persistence.container)
    }
}

struct RootView: View {
    @Bindable var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.selectedTab) {
            Tab("Tasks", systemImage: "checklist", value: AppTab.tasks) {
                TasksView()
            }
            Tab("Habits", systemImage: "flame", value: AppTab.habits) {
                HabitsView()
            }
            Tab("Studio", systemImage: "paintbrush.pointed", value: AppTab.studio) {
                StudioView()
            }
            Tab("Shortcuts", systemImage: "bolt.horizontal", value: AppTab.shortcuts) {
                ShortcutsGuideView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(DO.accent)
        .sheet(isPresented: $router.isQuickAddPresented) {
            QuickAddView()
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                TaskRepository.shared.purgeExpiredDeleted()
                WidgetSync.refresh()
                LiveActivityManager.shared.appBecameActive()
            } else if phase == .background {
                WidgetSync.refresh()
            }
        }
    }
}
