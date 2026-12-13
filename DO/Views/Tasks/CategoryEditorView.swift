import SwiftUI

/// Creates a category, or edits one when `category` is given.
struct CategoryEditorView: View {
    var category: TaskCategory?
    /// Called with the new category after it's created.
    var onCreate: (TaskCategory) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var symbol = TaskCategory.symbols[0]
    @State private var colorHex = TaskCategory.palette[0]
    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    private var repository: TaskRepository { .shared }
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: symbol)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color(hex: UInt32(colorHex))))
                        TextField("Category name", text: $name)
                            .font(.title3.weight(.semibold))
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .onSubmit(save)
                    }
                }

                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 12) {
                        ForEach(TaskCategory.palette, id: \.self) { hex in
                            Button { colorHex = hex } label: {
                                Circle()
                                    .fill(Color(hex: UInt32(hex)))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        if hex == colorHex {
                                            Circle().strokeBorder(.white, lineWidth: 2.5).padding(2)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Color \(TaskCategory.palette.firstIndex(of: hex).map { $0 + 1 } ?? 0)")
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                        ForEach(TaskCategory.symbols, id: \.self) { name in
                            Button { symbol = name } label: {
                                Image(systemName: name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(name == symbol ? .white : .secondary)
                                    .frame(width: 38, height: 38)
                                    .background(Circle().fill(name == symbol
                                                              ? AnyShapeStyle(Color(hex: UInt32(colorHex)))
                                                              : AnyShapeStyle(.quaternary)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if category != nil {
                    Section {
                        Button("Delete Category", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                    } footer: {
                        Text("Tasks and habits in this category are kept and move to No Category.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(category == nil ? "New Category" : "Edit Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .disabled(trimmed.isEmpty)
                }
            }
            .confirmationDialog("Delete this category?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let category { repository.deleteCategory(category) }
                    dismiss()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            if let category {
                name = category.name
                symbol = category.symbol
                colorHex = category.colorHex
            } else {
                nameFocused = true
            }
        }
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        if let category {
            category.name = trimmed
            category.symbol = symbol
            category.colorHex = colorHex
            repository.didEdit(category)
        } else if let created = repository.addCategory(name: trimmed, symbol: symbol, colorHex: colorHex) {
            onCreate(created)
        }
        dismiss()
    }
}

extension TaskCategory {
    var color: Color { Color(hex: UInt32(colorHex)) }
}
