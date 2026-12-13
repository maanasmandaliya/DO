import SwiftUI

struct TaskRow: View {
    let task: TaskItem
    var category: TaskCategory? = nil
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            if task.isDeleted {
                Image(systemName: "trash.circle")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            } else {
                CheckButton(isOn: task.isCompleted, action: onToggle)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.body.weight(.medium))
                    .strikethrough(task.isCompleted, color: .secondary)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(3)

                if task.isDeleted {
                    Text(task.daysUntilPurge == 1 ? "1 day left" : "\(task.daysUntilPurge) days left")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                } else if hasMeta {
                    HStack(spacing: 10) {
                        if let category {
                            HStack(spacing: 3) {
                                Image(systemName: category.symbol)
                                Text(category.name).lineLimit(1)
                            }
                            .foregroundStyle(category.color)
                        }
                        if let due = task.dueLabel, !task.isCompleted {
                            Label(due, systemImage: task.isOverdue ? "exclamationmark.circle.fill" : "calendar")
                                .foregroundStyle(task.isOverdue ? .red : .secondary)
                        }
                        if task.reminderDate != nil, !task.isCompleted {
                            Image(systemName: "bell.fill")
                                .accessibilityLabel("Reminder set")
                        }
                        if !task.notes.isEmpty {
                            Image(systemName: "text.alignleft")
                                .accessibilityLabel("Has notes")
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: DO.Radius.row))
        .opacity(task.isCompleted || task.isDeleted ? 0.75 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(task.isCompleted ? .isSelected : [])
    }

    private var hasMeta: Bool {
        category != nil || (!task.isCompleted && (task.dueDate != nil || task.reminderDate != nil)) || !task.notes.isEmpty
    }
}

/// The animated checkbox used in the app.
struct CheckButton: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(isOn ? Color.clear : Color.secondary.opacity(0.5), lineWidth: 1.8)
                Circle()
                    .fill(DO.accentGradient)
                    .scaleEffect(isOn ? 1 : 0.2)
                    .opacity(isOn ? 1 : 0)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.white)
                    .scaleEffect(isOn ? 1 : 0.4)
                    .opacity(isOn ? 1 : 0)
            }
            .frame(width: 26, height: 26)
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: isOn)
            .contentShape(Circle().inset(by: -8))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(isOn ? .success : .selection, trigger: isOn)
        .accessibilityLabel(isOn ? "Mark as not done" : "Mark as done")
    }
}
