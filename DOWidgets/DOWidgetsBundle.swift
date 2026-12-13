import SwiftUI
import WidgetKit

@main
struct DOWidgetsBundle: WidgetBundle {
    var body: some Widget {
        TaskLiveActivity()
        TodoWidget()
        HabitWidget()
    }
}
