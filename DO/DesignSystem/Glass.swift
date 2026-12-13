import SwiftUI

/// Design tokens and helpers for DO's glass language.
enum DO {
    enum Radius {
        static let card: CGFloat = 26
        static let row: CGFloat = 20
        static let chip: CGFloat = 14
    }

    static let accent = Color(hex: 0x4D5BFF)
    static let mint = Color(hex: 0x2EC5C9)
    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0x4D5BFF), Color(hex: 0x2EC5C9)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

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
                .stroke(
                    AngularGradient(colors: [DO.accent, DO.mint, DO.accent], center: .center),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                // A round cap on a near-zero trim draws a stray dot at 12 o'clock.
                .opacity(progress > 0 ? 1 : 0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
        }
    }
}
