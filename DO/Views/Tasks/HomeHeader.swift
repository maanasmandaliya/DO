import SwiftUI

struct HomeHeader: View {
    let buckets: TaskBuckets

    private var progress: Double {
        let done = buckets.completedToday.count
        let total = done + buckets.today.count
        return total == 0 ? (buckets.completed.isEmpty ? 0 : 1) : Double(done) / Double(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.footnote.weight(.semibold))
                        .textCase(.uppercase)
                        .tracking(1)
                        .foregroundStyle(.secondary)
                    Text("DO")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .foregroundStyle(DO.accentGradient)
                    Text(summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                Spacer()
                ZStack {
                    ProgressRing(progress: progress)
                    VStack(spacing: -2) {
                        Text("\(buckets.pending.count)")
                            .font(DO.display(24))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("left")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 78, height: 78)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(buckets.pending.count) tasks left")
            }
        }
        .padding(20)
        .glassCard()
    }

    private var summary: String {
        let today = buckets.today.count
        let upcoming = buckets.upcoming.count
        switch (today, upcoming) {
        case (0, 0): return buckets.completed.isEmpty ? "Nothing planned yet" : "Everything's done"
        case (_, 0): return "\(today) for today"
        case (0, _): return "\(upcoming) upcoming"
        default: return "\(today) for today · \(upcoming) upcoming"
        }
    }
}

/// Start / end / restart the Lock Screen Live Activity.
struct LiveActivityControl: View {
    @Bindable var manager: LiveActivityManager

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(manager.isRunning ? DO.mint : .secondary)
                .symbolEffect(.pulse, isActive: manager.isRunning)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("Lock Screen")
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            if manager.isRunning {
                Menu {
                    Button("Restart", systemImage: "arrow.clockwise") {
                        Task { await manager.restart() }
                    }
                    Button("End", systemImage: "stop.fill", role: .destructive) {
                        Task { await manager.end() }
                    }
                } label: {
                    Text("Live")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.glass)
            } else {
                Button("Start") { manager.start() }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.glassProminent)
                    .disabled(manager.status == .disabledBySystem)
            }
        }
        .padding(12)
        .glassEffect(.regular.tint(manager.isRunning ? DO.mint.opacity(0.12) : .clear),
                     in: .rect(cornerRadius: 18))
        .animation(.snappy, value: manager.status)
    }

    private var icon: String {
        switch manager.status {
        case .running: "lock.iphone"
        case .off: "iphone.slash"
        case .disabledBySystem: "exclamationmark.lock"
        }
    }

    private var subtitle: String {
        if let error = manager.lastError { return error }
        switch manager.status {
        case .running: return "Your list is live on the Lock Screen & Dynamic Island"
        case .off: return "Pin your tasks to the Lock Screen"
        case .disabledBySystem: return "Enable Live Activities for DO in Settings"
        }
    }
}
