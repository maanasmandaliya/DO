import Foundation

/// Locations and identifiers shared between the DO app and its widget extension.
///
/// Everything lives in the App Group container so both processes read the same
/// task store, appearance settings and Live Activity background image.
enum SharedStorage {
    /// Read from Info.plist (`DOAppGroup`), which is filled in from `Config/Base.xcconfig`.
    static let appGroupID: String =
        Bundle.main.object(forInfoDictionaryKey: "DOAppGroup") as? String ?? "group.com.example.do"

    static var containerURL: URL {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return url
        }
        // Fallback keeps the app usable when the App Group entitlement is missing
        // (for example an unsigned build); the widget will then show defaults.
        let fallback = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        return fallback
    }

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroupID) ?? .standard }

    static var storeURL: URL { containerURL.appending(path: "DO.store") }

    static var liveActivityDirectory: URL {
        let url = containerURL.appending(path: "LiveActivity", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Processed (cropped, downscaled, blurred) image rendered by the Live Activity.
    static var backgroundImageURL: URL { liveActivityDirectory.appending(path: "background.jpg") }
    /// The untouched photo the user picked, kept so blur can be re-applied later.
    static var originalImageURL: URL { liveActivityDirectory.appending(path: "original.jpg") }
}

/// Deep links handled by the app (`do-tasks://…`).
enum DOLink {
    static let scheme = "do-tasks"
    static let home = URL(string: "do-tasks://home")!
    static let quickAdd = URL(string: "do-tasks://quickadd")!
    static let studio = URL(string: "do-tasks://studio")!
    static let habits = URL(string: "do-tasks://habits")!
}
