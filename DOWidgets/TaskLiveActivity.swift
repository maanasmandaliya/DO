import ActivityKit
import SwiftUI
import WidgetKit

struct TaskLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DOActivityAttributes.self) { context in
            LockScreenPresentation(state: context.state)
                // Clear: the view paints its own full-bleed surface, so the system tint
                // never shows as a band around it.
                .activityBackgroundTint(Color.clear)
                .activitySystemActionForegroundColor(context.state.appearance.textColor.color)
                .widgetURL(DOLink.home)
        } dynamicIsland: { context in
            let state = context.state
            let a = state.appearance
            return DynamicIsland {
                // Expanded: only the tasks and their tick column.
                DynamicIslandExpandedRegion(.bottom) {
                    IslandTaskList(state: state)
                        .padding(.horizontal, 8)
                        .padding(.top, 2)
                }
            } compactLeading: {
                if a.showInDynamicIsland { DOMark(size: 20) }
            } compactTrailing: {
                if a.showInDynamicIsland { IslandCountBadge(state: state) }
            } minimal: {
                if a.showInDynamicIsland { DOMark(size: 18) }
            }
            .keylineTint(a.showInDynamicIsland ? a.checkboxColor.color : .clear)
            .widgetURL(DOLink.home)
        }
        .supplementalActivityFamilies([.small, .medium])
    }
}

/// Picks the right layout for the presentation: the full Lock Screen card, or a
/// condensed summary for Apple Watch Smart Stack / CarPlay (`.small`).
private struct LockScreenPresentation: View {
    let state: DOActivityAttributes.ContentState
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small:
            SmallSummary(state: state)
        default:
            LockScreenActivityView(state: state, photo: LASurface.storedPhoto(for: state.appearance))
        }
    }
}

private struct SmallSummary: View {
    let state: DOActivityAttributes.ContentState

    var body: some View {
        let a = state.appearance
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                DOMark(size: 16)
                Text(state.pendingCount == 0 ? "All done" : "\(state.pendingCount) left")
                    .font(a.font(14, weight: .bold))
                Spacer(minLength: 0)
                LAProgressRing(progress: state.progress, tint: a.checkboxColor.color, size: 16, lineWidth: 2)
            }
            if let next = state.tasks.first(where: { !$0.isDone }) {
                Text(next.title)
                    .font(a.font(13, weight: .medium))
                    .lineLimit(2)
                    .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .padding(10)
    }
}
