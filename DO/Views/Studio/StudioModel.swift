import SwiftUI
import Observation

/// Holds the Studio's appearance. Every change is saved and pushed to the
/// Live Activity straight away; there is no separate "apply" step.
@MainActor
@Observable
final class StudioModel {
    var appearance: LiveActivityAppearance {
        didSet {
            guard appearance != oldValue else { return }
            if appearance.backgroundBlur != oldValue.backgroundBlur { reprocessPhoto() }
            scheduleSave()
        }
    }

    /// Photo shown in the preview and on the Lock Screen (cropped and blurred).
    private(set) var previewPhoto: UIImage?
    private var originalPhoto: UIImage?
    private var processTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?

    init() {
        appearance = AppearanceStore.load()
        originalPhoto = BackgroundImageProcessor.loadOriginal()
        previewPhoto = UIImage(contentsOfFile: SharedStorage.backgroundImageURL.path)
    }

    var hasPhoto: Bool { originalPhoto != nil }

    // MARK: Photos

    func usePhoto(data: Data) {
        guard let image = UIImage(data: data) else { return }
        try? BackgroundImageProcessor.saveOriginal(data)
        originalPhoto = image
        appearance.backgroundKind = .photo
        reprocessPhoto(immediately: true)
    }

    /// Re-crops and re-blurs the photo, writes it for the widget, then refreshes.
    private func reprocessPhoto(immediately: Bool = false) {
        guard let original = originalPhoto else { return }
        let blur = appearance.backgroundBlur
        processTask?.cancel()
        processTask = Task { [weak self] in
            if !immediately { try? await Task.sleep(for: .milliseconds(140)) }
            guard !Task.isCancelled else { return }
            let image = await Task.detached(priority: .userInitiated) {
                BackgroundImageProcessor.process(original, blur: blur)
            }.value
            guard !Task.isCancelled, let self else { return }
            self.previewPhoto = image
            if let image { try? BackgroundImageProcessor.saveProcessed(image) }
            // A new revision makes the Live Activity re-read the image file.
            self.appearance.photoRevision += 1
        }
    }

    // MARK: Saving

    /// Saves right away so the app stays in sync, and coalesces Live Activity
    /// updates while a slider is being dragged.
    private func scheduleSave() {
        AppearanceStore.save(appearance)
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await LiveActivityManager.shared.sync()
        }
    }

    func resetToDefaults() {
        var defaults = LiveActivityAppearance.default
        defaults.photoRevision = appearance.photoRevision
        appearance = defaults
    }
}
