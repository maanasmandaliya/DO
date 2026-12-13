import SwiftUI

/// An always-there row at the top of the list: tap, type, hit return.
/// It keeps the keyboard up so several tasks can be added in a row.
struct NewTaskRow: View {
    /// New tasks go into this category (the one the list is filtered to).
    var categoryID: UUID? = nil
    var placeholder = "New task"
    @State private var text = ""
    @FocusState private var focused: Bool

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(focused ? DO.accent : .secondary)
                .frame(width: 26, height: 26)
                .overlay {
                    Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        .foregroundStyle(focused ? DO.accent : .secondary.opacity(0.6))
                }

            TextField(placeholder, text: $text)
                .font(.body.weight(.medium))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(add)
                .textInputAutocapitalization(.sentences)

            if !trimmed.isEmpty {
                Button(action: add) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DO.onAccent)
                        .frame(width: 28, height: 28)
                        .background(DO.accent, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add task")
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: DO.Radius.row))
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        .animation(.snappy, value: trimmed.isEmpty)
        .sensoryFeedback(.success, trigger: addedCount)
    }

    @State private var addedCount = 0

    private func add() {
        guard !trimmed.isEmpty else {
            focused = false
            return
        }
        withAnimation(.snappy) {
            TaskRepository.shared.add(title: trimmed, categoryID: categoryID)
        }
        text = ""
        addedCount += 1
        focused = true   // stay ready for the next one
    }
}
