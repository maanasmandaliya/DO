import SwiftUI

/// Design tokens and helpers for DO's glass language.
enum DO {
    enum Radius {
        static let card: CGFloat = 26
        static let row: CGFloat = 20
        static let chip: CGFloat = 14
    }

    /// The app is strictly black and white: black in Light Mode, white in Dark Mode.
    /// Only user content (categories, habits, Live Activity choices) carries color.
    /// `UIColor.label` rather than `Color.primary`: on glass, `.primary` is rendered
    /// as a faded vibrant gray, while `.label` stays solid black or white.
    static let accent = Color(uiColor: .label)
    /// Text and icons drawn on top of an `accent` fill: white in Light Mode, black in Dark Mode.
    static let onAccent = Color(uiColor: .systemBackground)
    /// Track color for switches. A white track in Dark Mode would hide the white knob,
    /// so Dark Mode uses gray instead.
    static let switchTint = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .systemGray : .label })

    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension View {
    /// A floating glass card.
    func glassCard(cornerRadius: CGFloat = DO.Radius.card, interactive: Bool = false) -> some View {
        glassEffect(interactive ? .regular.interactive() : .regular, in: .rect(cornerRadius: cornerRadius))
    }

    /// Strips the default List chrome so glass rows can float over the background.
    func floatingListRow(top: CGFloat = 4, bottom: CGFloat = 4) -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: top, leading: 16, bottom: bottom, trailing: 16))
    }
}

/// Section heading used throughout the app.
struct SectionLabel: View {
    let title: String
    var count: Int? = nil
    var systemImage: String? = nil
    /// Colors the icon, e.g. with a category's color.
    var tint: Color? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.secondary))
            }
            Text(title)
            if let count {
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .contentTransition(.numericText())
            }
        }
        .font(.footnote.weight(.semibold))
        .textCase(.uppercase)
        .tracking(0.8)
        .foregroundStyle(.secondary)
    }
}

/// Animated circular progress used in the home header.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 7

    var body: some View {
        ZStack {
            Circle()
                .stroke(.primary.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(DO.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // A round cap on a near-zero trim draws a stray dot at 12 o'clock.
                .opacity(progress > 0 ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
        }
    }
}
