import SwiftUI
import UIKit

// MARK: - Surface

/// The whole Live Activity background, drawn edge to edge with no inner card, so
/// the system's own rounded frame is the only edge you see.
///
/// Solid colors turn into Liquid Glass as `liquidGlass` rises: the color thins
/// out, a soft frost veil and a specular sheen take over, and at 100% only clear
/// glass is left over the Lock Screen.
struct LASurface: View {
    let appearance: LiveActivityAppearance
    var photo: UIImage?

    var body: some View {
        let a = appearance
        let glass = a.backgroundKind == .solid ? a.liquidGlass : 0.35
        ZStack {
            switch a.backgroundKind {
            case .solid:
                a.solidColor.color.opacity(1 - 0.92 * a.liquidGlass)
            case .photo:
                Group {
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFill()
                    } else {
                        a.solidColor.color
                    }
                    if a.backgroundBrightness < 0 {
                        Color.black.opacity(-a.backgroundBrightness)
                    } else if a.backgroundBrightness > 0 {
                        Color.white.opacity(a.backgroundBrightness)
                    }
                }
                .opacity(a.backgroundOpacity)
            }

            // Frost veil: only reads as glass once there's some transparency.
            Color.white.opacity(a.glassFrost * 0.14 * glass)

            // Specular sheen along the top-left edge.
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.30 * a.highlightIntensity * (0.3 + 0.7 * glass)), location: 0),
                    .init(color: .white.opacity(0.03 * a.highlightIntensity), location: 0.5),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    /// Loads the processed photo written by the app into the App Group.
    static func storedPhoto(for appearance: LiveActivityAppearance) -> UIImage? {
        guard appearance.backgroundKind == .photo else { return nil }
        return UIImage(contentsOfFile: SharedStorage.backgroundImageURL.path)
    }
}

// MARK: - Checkbox

struct LACheckbox: View {
    let isDone: Bool
    let style: LiveActivityAppearance.CheckboxStyle
    let color: Color
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            switch style {
            case .circle:
                Circle().strokeBorder(color.opacity(0.9), lineWidth: 1.6)
                if isDone {
                    Circle().fill(color)
                    check
                }
            case .square:
                let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                shape.strokeBorder(color.opacity(0.9), lineWidth: 1.6)
                if isDone {
                    shape.fill(color)
                    check
                }
            case .ring:
                Circle().strokeBorder(color, lineWidth: 1.6)
                if isDone {
                    Circle().fill(color).padding(size * 0.24)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private var check: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.52, weight: .bold, design: .rounded))
            .foregroundStyle(.black.opacity(0.72))
    }
}

// MARK: - Progress

struct LAProgressBar: View {
    let progress: Double
    let style: LiveActivityAppearance.ProgressStyle
    let tint: Color
    var total: Int = 0
    var done: Int = 0

    var body: some View {
        switch style {
        case .segments where total > 0 && total <= 12:
            HStack(spacing: 3) {
                ForEach(0..<total, id: \.self) { index in
                    Capsule()
                        .fill(index < done ? tint : Color.white.opacity(0.2))
                }
            }
            .frame(height: 4)
        default:
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.2))
                    Capsule()
                        .fill(LinearGradient(colors: [tint.opacity(0.75), tint], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, proxy.size.width * progress))
                }
            }
            .frame(height: 4)
        }
    }
}

struct LAProgressRing: View {
    let progress: Double
    let tint: Color
    var size: CGFloat = 18
    var lineWidth: CGFloat = 2.5

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.22), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.02, progress))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Task row

struct LATaskRow: View {
    let task: ActivityTask
    let appearance: LiveActivityAppearance
    var interactive: Bool = true
    var textColor: Color? = nil
    var showsDue: Bool = true
    /// Lock Screen always crosses out completed tasks, whatever the completed style.
    var alwaysStrike: Bool = false

    var body: some View {
        if interactive {
            Button(intent: ToggleTaskIntent(taskID: task.id)) { content }
                .buttonStyle(.plain)
        } else {
            content
        }
    }

    private var content: some View {
        let a = appearance
        let strike = task.isDone && (alwaysStrike || a.completedStyle != .faded)
        let fade = task.isDone && a.completedStyle != .strikethrough
        let color = textColor ?? a.textColor.color
        return HStack(spacing: 9) {
            LACheckbox(isDone: task.isDone, style: a.checkboxStyle, color: a.checkboxColor.color,
                       size: a.fontSize + 2)
            Text(task.title)
                .font(a.font)
                .foregroundStyle(color.opacity(fade ? 0.45 : 1))
                .lineLimit(1)
                // Drawn by hand: the Live Activity renderer ignores `.strikethrough`.
                .overlay {
                    if strike {
                        Capsule()
                            .fill(color.opacity(0.65))
                            .frame(height: max(1, a.fontSize / 12))
                    }
                }
            Spacer(minLength: 4)
            if let hex = task.categoryHex {
                Circle()
                    .fill(Color(red: Double((hex >> 16) & 0xFF) / 255,
                                green: Double((hex >> 8) & 0xFF) / 255,
                                blue: Double(hex & 0xFF) / 255))
                    .frame(width: a.fontSize * 0.45, height: a.fontSize * 0.45)
                    .opacity(task.isDone ? 0.45 : 1)
            }
            if showsDue, let due = task.dueLabel, !task.isDone {
                Text(due)
                    .font(a.font(max(10, a.fontSize - 4), weight: .semibold))
                    .foregroundStyle(task.isOverdue ? Color(red: 1, green: 0.45, blue: 0.42) : color.opacity(0.6))
                    .lineLimit(1)
            }
        }
        .contentShape(Rectangle())
    }
}
