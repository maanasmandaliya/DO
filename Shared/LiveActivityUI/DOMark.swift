import SwiftUI

/// The DO app mark: a small glassy tile with a check. Used wherever the system
/// expects "the app icon" in a Live Activity, since asset app icons can't be drawn there.
struct DOMark: View {
    var size: CGFloat = 22

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        ZStack {
            shape.fill(
                LinearGradient(
                    colors: [Color(red: 0.30, green: 0.36, blue: 1.0), Color(red: 0.18, green: 0.77, blue: 0.79)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            shape.fill(
                LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center)
            )
            shape.strokeBorder(.white.opacity(0.5), lineWidth: max(0.5, size * 0.04))
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.48, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: size * 0.04, y: size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("DO")
    }
}
