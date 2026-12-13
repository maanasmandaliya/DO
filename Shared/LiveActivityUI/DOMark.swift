import SwiftUI

/// The DO app mark: a small glassy tile with a check. Used wherever the system
/// expects "the app icon" in a Live Activity, since asset app icons can't be drawn there.
struct DOMark: View {
    var size: CGFloat = 22

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        ZStack {
            shape.fill(.white)
            shape.strokeBorder(.black.opacity(0.12), lineWidth: max(0.5, size * 0.04))
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.48, weight: .heavy, design: .rounded))
                .foregroundStyle(.black)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("DO")
    }
}
