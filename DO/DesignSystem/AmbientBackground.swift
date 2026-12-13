import SwiftUI

/// Slowly drifting mesh gradient that sits behind every glass surface,
/// giving the glass something colorful to refract.
struct AmbientBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVisible = false

    /// The drift is driven by a throttled timeline instead of a `repeatForever`
    /// animation: that kept the full-screen mesh (and every glass layer sampling it)
    /// re-rendering at 120 fps in every tab, which flooded the render queue and froze
    /// the screen, and its implicit transaction leaked into unrelated animations.
    private var paused: Bool { reduceMotion || !isVisible || scenePhase != .active }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: paused)) { context in
            MeshGradient(
                width: 3, height: 3,
                points: Self.points(at: context.date),
                colors: scheme == .dark ? Self.dark : Self.light
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
    }

    /// Slow 18 s back-and-forth drift, eased with a cosine.
    private static func points(at date: Date) -> [SIMD2<Float>] {
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 18) / 18
        let wave = Float((1 - cos(t * 2 * .pi)) / 2)          // 0 → 1 → 0
        let d: Float = -0.08 + 0.20 * wave
        return [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5 + d * 0.6], [0.5 + d, 0.45 - d], [1, 0.5 - d * 0.5],
            [0, 1], [0.5 - d * 0.5, 1], [1, 1],
        ]
    }

    private static let light: [Color] = [
        Color(hex: 0xDCE2FF), Color(hex: 0xF4E8F6), Color(hex: 0xDDF3F6),
        Color(hex: 0xE9E3FF), Color(hex: 0xF7F5FF), Color(hex: 0xD6F1E8),
        Color(hex: 0xEDEFFF), Color(hex: 0xE4DCFA), Color(hex: 0xD8ECFA),
    ]

    private static let dark: [Color] = [
        Color(hex: 0x0B0E24), Color(hex: 0x1A1240), Color(hex: 0x06222B),
        Color(hex: 0x141A4A), Color(hex: 0x0A0B14), Color(hex: 0x0B2F2A),
        Color(hex: 0x0A0C1C), Color(hex: 0x24133D), Color(hex: 0x0A1B33),
    ]
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
