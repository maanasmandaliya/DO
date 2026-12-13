import SwiftUI
import UIKit

/// The Lock Screen / banner presentation of the DO Live Activity.
///
/// This exact view is also used by the Customization Studio's live preview,
/// so what users design is exactly what lands on their Lock Screen.
struct LockScreenActivityView: View {
    let state: DOActivityAttributes.ContentState
    var photo: UIImage?
    /// `false` in the in-app preview, where taps shouldn't run intents.
    var interactive: Bool = true

    private var a: LiveActivityAppearance { state.appearance }
    private var rowSpacing: CGFloat { a.density == .compact ? 4 : 9 }

    var body: some View {
        // Deliberately minimal: just the tasks and their tick column.
        VStack(alignment: .leading, spacing: rowSpacing) {
            if state.tasks.isEmpty {
                QuoteLine(text: state.quote ?? DOQuotes.all[0], appearance: a, color: a.textColor.color)
            } else {
                ForEach(state.tasks) { task in
                    LATaskRow(task: task, appearance: a, interactive: interactive,
                              showsDue: false, alwaysStrike: true)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        // Fill the whole Live Activity frame so the system container never shows
        // around a smaller inset card (that was the visible "border").
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background { LASurface(appearance: a, photo: photo) }
    }
}

/// The empty-state line: a short positive quote.
struct QuoteLine: View {
    let text: String
    let appearance: LiveActivityAppearance
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: appearance.fontSize * 0.85, weight: .semibold))
                .foregroundStyle(appearance.checkboxColor.color)
            Text(text)
                .font(appearance.font)
                .foregroundStyle(color.opacity(0.9))
                .lineLimit(2)
        }
    }
}

// MARK: - Dynamic Island content (shared so the Studio can preview it)

/// Rows for the expanded Dynamic Island. The island is always drawn on black by the
/// system, so only the accent color, font and checkbox style carry over.
struct IslandTaskList: View {
    let state: DOActivityAttributes.ContentState
    var interactive: Bool = true

    var body: some View {
        let a = state.appearance
        let tasks = Array(state.tasks.prefix(LiveActivityAppearance.islandTaskLimit))
        VStack(alignment: .leading, spacing: 6) {
            if tasks.isEmpty {
                QuoteLine(text: state.quote ?? DOQuotes.all[0], appearance: a, color: .white)
            }
            ForEach(tasks) { task in
                LATaskRow(task: task, appearance: a, interactive: interactive, textColor: .white,
                          showsDue: false, alwaysStrike: true)
            }
        }
    }
}

struct IslandCountBadge: View {
    let state: DOActivityAttributes.ContentState

    var body: some View {
        let tint = state.appearance.checkboxColor.color
        HStack(spacing: 4) {
            Text("\(state.pendingCount)")
                .font(.system(size: 15, weight: .bold, design: state.appearance.fontStyle.design))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(tint)
        }
    }
}
