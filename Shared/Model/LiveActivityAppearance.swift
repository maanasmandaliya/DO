import SwiftUI

/// Every customization the Studio exposes for the Live Activity.
///
/// It's small and Codable so it can ride inside `DOActivityAttributes.ContentState`
/// (ActivityKit caps the payload at 4 KB). That way, changing the appearance
/// re-renders the Live Activity immediately.
struct LiveActivityAppearance: Codable, Hashable, Sendable {

    // MARK: Background
    enum BackgroundKind: String, Codable, CaseIterable, Identifiable, Sendable {
        case solid, photo
        var id: String { rawValue }
        var label: String { self == .solid ? "Color" : "Photo" }

        // Older builds saved "gradient"; treat anything unknown as a solid color.
        init(from decoder: Decoder) throws {
            let raw = try decoder.singleValueContainer().decode(String.self)
            self = BackgroundKind(rawValue: raw) ?? .solid
        }
    }

    var backgroundKind: BackgroundKind = .solid
    var solidColor: RGBAColor = .init(hex: 0x14161C)
    /// How much Liquid Glass the solid color becomes: 0 = fully solid, 1 = clear glass.
    var liquidGlass: Double = 0.5
    /// -0.6 (darker) … 0.6 (brighter). Photos only.
    var backgroundBrightness: Double = -0.1
    /// Gaussian blur radius baked into the photo (0…40). Only meaningful for photos.
    var backgroundBlur: Double = 8
    /// 0.3 … 1. Photos only; lower values let the Lock Screen show through.
    var backgroundOpacity: Double = 1
    /// Bumped whenever a new photo is written, so renders never use a stale cache.
    var photoRevision: Int = 0

    // MARK: Glass
    /// Frost / diffusion veil over the glass (0…1). Live Activities can't do live
    /// backdrop blur, so this is drawn as a soft white veil.
    var glassFrost: Double = 0.35
    /// Specular sheen across the top edge (0…1).
    var highlightIntensity: Double = 0.5

    // MARK: Tasks
    enum FontStyle: String, Codable, CaseIterable, Identifiable, Sendable {
        case rounded, standard, serif, mono
        var id: String { rawValue }
        var label: String {
            switch self {
            case .rounded: "Rounded"
            case .standard: "Default"
            case .serif: "Serif"
            case .mono: "Mono"
            }
        }
        var design: Font.Design {
            switch self {
            case .rounded: .rounded
            case .standard: .default
            case .serif: .serif
            case .mono: .monospaced
            }
        }
    }

    enum CheckboxStyle: String, Codable, CaseIterable, Identifiable, Sendable {
        case circle, square, ring
        var id: String { rawValue }
        var label: String {
            switch self {
            case .circle: "Circle"
            case .square: "Square"
            case .ring: "Ring"
            }
        }
    }

    enum CompletedStyle: String, Codable, CaseIterable, Identifiable, Sendable {
        case strikethrough, faded, both
        var id: String { rawValue }
        var label: String {
            switch self {
            case .strikethrough: "Strike"
            case .faded: "Fade"
            case .both: "Both"
            }
        }
    }

    enum ProgressStyle: String, Codable, CaseIterable, Identifiable, Sendable {
        case bar, segments, ring
        var id: String { rawValue }
        var label: String {
            switch self {
            case .bar: "Bar"
            case .segments: "Segments"
            case .ring: "Ring"
            }
        }
    }

    var fontStyle: FontStyle = .rounded
    var fontSize: Double = 15
    var textColor: RGBAColor = .white
    var checkboxStyle: CheckboxStyle = .circle
    var checkboxColor: RGBAColor = .init(hex: 0x7CE7C9)
    var completedStyle: CompletedStyle = .both
    var progressStyle: ProgressStyle = .bar

    // MARK: Layout
    enum Density: String, Codable, CaseIterable, Identifiable, Sendable {
        case compact, expanded
        var id: String { rawValue }
        var label: String { self == .compact ? "Compact" : "Expanded" }
    }

    var visibleTaskCount: Int = 4
    var showDate: Bool = true
    var showProgress: Bool = true
    var showCompleted: Bool = true
    var density: Density = .compact
    /// When off, the compact and minimal Dynamic Island views are left empty so
    /// the island stays a plain pill. iOS has no API to opt out of the island
    /// entirely, so this is as close as an app can get.
    var showInDynamicIsland: Bool = true

    // MARK: Categories
    /// Only this category's tasks (a `TaskCategory` id); nil shows every task.
    var categoryFilter: String? = nil
    /// A dot in each task's category color when showing every task.
    var showCategoryColors: Bool = true

    static let `default` = LiveActivityAppearance()

    // MARK: System limits

    /// The Lock Screen presentation is capped at 160 pt of height, so the number of
    /// rows that actually fit depends on density, font size and the header.
    var effectiveTaskLimit: Int {
        let rowHeight = (density == .compact ? 1.45 : 1.95) * fontSize
        // The Lock Screen card is rows only, so only the insets eat into the height.
        let available = 160.0 - 36 /*insets*/
        let fitting = max(1, Int(available / rowHeight))
        return min(visibleTaskCount, fitting, Self.maxVisibleTasks)
    }

    static let maxVisibleTasks = 6
    /// The expanded Dynamic Island has room for about three rows.
    static let islandTaskLimit = 3

    var font: Font { .system(size: fontSize, weight: .medium, design: fontStyle.design) }
    func font(_ size: Double, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: fontStyle.design)
    }

}

/// Persists the applied appearance in the App Group so both processes see it.
enum AppearanceStore {
    private static let key = "liveActivityAppearance.v1"

    static func load() -> LiveActivityAppearance {
        guard let data = SharedStorage.defaults.data(forKey: key) else { return .default }
        if let value = try? JSONDecoder().decode(LiveActivityAppearance.self, from: data) {
            return value
        }
        // Saved by an older version that lacked newer settings: lay the saved
        // values over the defaults so nothing the user chose is lost.
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let defaultsData = try? JSONEncoder().encode(LiveActivityAppearance.default),
              var merged = try? JSONSerialization.jsonObject(with: defaultsData) as? [String: Any]
        else { return .default }
        merged.merge(saved) { _, new in new }
        guard let mergedData = try? JSONSerialization.data(withJSONObject: merged),
              let value = try? JSONDecoder().decode(LiveActivityAppearance.self, from: mergedData)
        else { return .default }
        return value
    }

    static func save(_ appearance: LiveActivityAppearance) {
        guard let data = try? JSONEncoder().encode(appearance) else { return }
        SharedStorage.defaults.set(data, forKey: key)
    }
}
