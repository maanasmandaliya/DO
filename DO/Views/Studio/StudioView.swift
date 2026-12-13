import SwiftUI
import SwiftData
import PhotosUI

/// Customization Studio: design the Live Activity with a live, pixel-accurate preview.
struct StudioView: View {
    @State private var model = StudioModel()
    @State private var page: Page = .background
    @State private var previewMode: PreviewMode = .lockScreen
    @State private var photoItem: PhotosPickerItem?
    @Query private var tasks: [TaskItem] // re-render the preview when tasks change
    @Query(sort: [SortDescriptor(\TaskCategory.sortIndex), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]

    enum Page: String, CaseIterable, Identifiable {
        case live = "Live", background = "Background", glass = "Glass", tasks = "Tasks", layout = "Layout"
        var id: String { rawValue }
        var icon: String {
            switch self {
            case .live: "dot.radiowaves.left.and.right"
            case .background: "photo"
            case .glass: "square.on.square"
            case .tasks: "checklist"
            case .layout: "rectangle.3.group"
            }
        }
    }

    enum PreviewMode: String, CaseIterable, Identifiable {
        case lockScreen = "Lock Screen", island = "Dynamic Island"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    preview
                    pagePicker
                    controls
                        .id(page)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    Color.clear.frame(height: 60)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { AmbientBackground() }
            .navigationTitle("Studio")
            .toolbar { toolbar }
            .animation(.snappy, value: page)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        model.usePhoto(data: data)
                    }
                    photoItem = nil
                }
            }
        }
    }

    // MARK: Preview

    private var previewState: DOActivityAttributes.ContentState {
        _ = tasks.count
        return LiveActivityManager.shared.makeState(appearance: model.appearance)
    }

    private var preview: some View {
        VStack(spacing: 10) {
            Picker("Preview", selection: $previewMode.animation(.snappy)) {
                ForEach(PreviewMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            Group {
                switch previewMode {
                case .lockScreen:
                    LockScreenMock(state: previewState, photo: model.appearance.backgroundKind == .photo ? model.previewPhoto : nil)
                case .island:
                    IslandMock(state: previewState)
                }
            }
            .transition(.blurReplace)
        }
    }

    private var pagePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(Page.allCases) { item in
                        Button {
                            page = item
                        } label: {
                            Label(item.rawValue, systemImage: item.icon)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .foregroundStyle(page == item ? Color.white : Color.primary)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(page == item ? .regular.tint(DO.accent).interactive() : .regular.interactive(),
                                     in: .capsule)
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: page)
    }

    // MARK: Pages

    @ViewBuilder
    private var controls: some View {
        switch page {
        case .live: livePage
        case .background: backgroundPage
        case .glass: glassPage
        case .tasks: tasksPage
        case .layout: layoutPage
        }
    }

    private var livePage: some View {
        VStack(spacing: 16) {
            StudioPanel(title: "Live Activity") {
                LiveActivityControl(manager: LiveActivityManager.shared)
                Toggle("Start automatically when DO opens", isOn: Bindable(LiveActivityManager.shared).autoStart)
                    .font(.subheadline)
            }
            StudioPanel(
                title: "How it behaves",
                footnote: "iOS keeps a Live Activity for up to 8 hours, then leaves it on the Lock Screen for up to 4 more. With auto-start on, DO starts a fresh one each time you open the app."
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    infoRow("checkmark.circle", "Tap a checkbox on the Lock Screen to complete a task, no unlock needed.")
                    infoRow("plus.circle", "The + button opens Quick Add. Live Activities can't take text input directly.")
                    infoRow("arrow.triangle.2.circlepath", "Every change in the app, Shortcuts or Siri updates it instantly.")
                }
            }
        }
    }

    private var backgroundPage: some View {
        VStack(spacing: 16) {
            StudioPanel(title: "Background") {
                StudioSegmented(title: "Style", options: LiveActivityAppearance.BackgroundKind.allCases,
                                selection: $model.appearance.backgroundKind) { $0.label }

                switch model.appearance.backgroundKind {
                case .solid:
                    ColorSwatchRow(title: "Color", color: $model.appearance.solidColor, presets: ColorSwatchRow.solids)
                    StudioSlider(title: "Liquid Glass", value: $model.appearance.liquidGlass,
                                 format: { $0 == 0 ? "Solid" : $0 >= 0.99 ? "Clear" : "\(Int($0 * 100))%" })
                case .photo:
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label(model.hasPhoto ? "Choose Another Photo" : "Choose from Photos", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    StudioSlider(title: "Blur", value: $model.appearance.backgroundBlur, range: 0...40,
                                 format: { "\(Int($0))" })
                        .disabled(!model.hasPhoto)
                    StudioSlider(title: "Brightness", value: $model.appearance.backgroundBrightness, range: -0.6...0.6,
                                 format: { String(format: "%+.0f", $0 * 100) })
                    StudioSlider(title: "Opacity", value: $model.appearance.backgroundOpacity, range: 0.3...1)
                }
            }
            .animation(.snappy, value: model.appearance.backgroundKind)

            if model.appearance.backgroundKind == .photo {
                Text("Photos are cropped to the Lock Screen banner and downscaled, because Live Activities have a small memory budget. Blur is baked into the image.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
        }
    }

    private var glassPage: some View {
        StudioPanel(title: "Glass", footnote: "Liquid Glass turns the solid color into clear glass. Live Activities can't blur what's behind them, so Frost is drawn as a soft veil.") {
            StudioSlider(title: "Liquid Glass", value: $model.appearance.liquidGlass,
                         format: { $0 == 0 ? "Solid" : $0 >= 0.99 ? "Clear" : "\(Int($0 * 100))%" })
                .disabled(model.appearance.backgroundKind != .solid)
            StudioSlider(title: "Frost", value: $model.appearance.glassFrost)
            StudioSlider(title: "Highlight", value: $model.appearance.highlightIntensity)
        }
    }

    private var tasksPage: some View {
        VStack(spacing: 16) {
            StudioPanel(title: "Typography") {
                StudioSegmented(title: "Font", options: LiveActivityAppearance.FontStyle.allCases,
                                selection: $model.appearance.fontStyle) { $0.label }
                StudioSlider(title: "Size", value: $model.appearance.fontSize, range: 12...19, step: 1,
                             format: { "\(Int($0)) pt" })
                ColorSwatchRow(title: "Text color", color: $model.appearance.textColor, presets: ColorSwatchRow.texts)
            }
            StudioPanel(title: "Checkboxes & progress") {
                StudioSegmented(title: "Checkbox", options: LiveActivityAppearance.CheckboxStyle.allCases,
                                selection: $model.appearance.checkboxStyle) { $0.label }
                ColorSwatchRow(title: "Accent color", color: $model.appearance.checkboxColor, presets: ColorSwatchRow.accents)
                StudioSegmented(title: "Completed tasks", options: LiveActivityAppearance.CompletedStyle.allCases,
                                selection: $model.appearance.completedStyle) { $0.label }
                StudioSegmented(title: "Progress", options: LiveActivityAppearance.ProgressStyle.allCases,
                                selection: $model.appearance.progressStyle) { $0.label }
            }
        }
    }

    private var layoutPage: some View {
        StudioPanel(
            title: "Layout",
            footnote: "iOS limits the Lock Screen Live Activity to 160 pt of height, so DO shows as many rows as fit: \(model.appearance.effectiveTaskLimit) with these settings. The expanded Dynamic Island shows up to \(LiveActivityAppearance.islandTaskLimit), always on the system's black background."
        ) {
            HStack {
                Text("Category").font(.subheadline)
                Spacer()
                Picker("Category", selection: $model.appearance.categoryFilter) {
                    Label("All Tasks", systemImage: "tray.full").tag(String?.none)
                    ForEach(categories) { category in
                        Label(category.name, systemImage: category.symbol).tag(String?.some(category.id.uuidString))
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(categories.isEmpty)
            }
            if model.appearance.categoryFilter == nil || !categories.contains(where: { $0.id.uuidString == model.appearance.categoryFilter }) {
                Toggle("Show category colors", isOn: $model.appearance.showCategoryColors)
                    .font(.subheadline)
                    .disabled(categories.isEmpty)
            }
            Stepper(value: $model.appearance.visibleTaskCount, in: 1...LiveActivityAppearance.maxVisibleTasks) {
                HStack {
                    Text("Visible tasks").font(.subheadline)
                    Spacer()
                    Text("\(model.appearance.visibleTaskCount)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            StudioSegmented(title: "Density", options: LiveActivityAppearance.Density.allCases,
                            selection: $model.appearance.density) { $0.label }
            Toggle("Show date", isOn: $model.appearance.showDate).font(.subheadline)
            Toggle("Show progress", isOn: $model.appearance.showProgress).font(.subheadline)
            Toggle("Show completed tasks", isOn: $model.appearance.showCompleted).font(.subheadline)
            Toggle("Show in Dynamic Island", isOn: $model.appearance.showInDynamicIsland).font(.subheadline)
            if !model.appearance.showInDynamicIsland {
                Text("The island stays a plain pill. iOS doesn't let apps remove it completely, so a long press still shows your tasks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(.snappy, value: model.appearance.showInDynamicIsland)
        .animation(.snappy, value: model.appearance.categoryFilter)
    }

    private func infoRow(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon).foregroundStyle(DO.accent)
        }
    }

    // MARK: Chrome

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button("Reset to Defaults", systemImage: "wand.and.sparkles") { model.resetToDefaults() }
            } label: {
                Image(systemName: "ellipsis")
            }
        }
    }

}

// MARK: - Mock device surfaces

/// A miniature Lock Screen showing the real Live Activity view.
struct LockScreenMock: View {
    let state: DOActivityAttributes.ContentState
    let photo: UIImage?

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: -4) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.footnote.weight(.semibold))
                Text(Date.now, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 58, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white.opacity(0.9))
            .padding(.top, 12)

            LockScreenActivityView(state: state, photo: photo, interactive: false)
                .frame(maxHeight: 160, alignment: .top)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [Color(hex: 0x1B2346), Color(hex: 0x3A2252), Color(hex: 0x0E3A44)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(.white.opacity(0.15)))
        .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Lock Screen preview")
    }
}

/// Compact, minimal and expanded Dynamic Island, built from the widget's own pieces.
struct IslandMock: View {
    let state: DOActivityAttributes.ContentState

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                // Compact
                let shown = state.appearance.showInDynamicIsland
                HStack {
                    if shown {
                        DOMark(size: 22)
                        Spacer()
                        IslandCountBadge(state: state)
                    }
                }
                .padding(.horizontal, 10)
                .frame(width: shown ? 210 : 126, height: 36)
                .background(Capsule().fill(.black))

                // Minimal
                if shown {
                    DOMark(size: 22)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(.black))
                }
            }

            // Expanded
            IslandTaskList(state: state, interactive: false)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 44, style: .continuous).fill(.black))
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [Color(hex: 0xEDEFFF), Color(hex: 0xDCE6F8)], startPoint: .top, endPoint: .bottom)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }
}
