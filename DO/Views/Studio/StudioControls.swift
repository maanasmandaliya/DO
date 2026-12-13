import SwiftUI

/// A titled glass panel grouping Studio controls.
struct StudioPanel<Content: View>: View {
    let title: String
    var footnote: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel(title: title)
            content
            if let footnote {
                Label(footnote, systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 24)
    }
}

struct StudioSlider: View {
    let title: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var step: Double? = nil
    var format: (Double) -> String = { "\(Int(($0 * 100).rounded()))%" }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(format(value))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
            }
            if let step {
                Slider(value: $value, in: range, step: step)
            } else {
                Slider(value: $value, in: range)
            }
        }
    }
}

struct StudioSegmented<Option: Hashable & Identifiable>: View {
    let title: String
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline)
            Picker(title, selection: $selection) {
                ForEach(options) { option in
                    Text(label(option)).tag(option)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}

/// A row of preset swatches plus the system color picker.
struct ColorSwatchRow: View {
    let title: String
    @Binding var color: RGBAColor
    var presets: [RGBAColor]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            color = preset
                        } label: {
                            Circle()
                                .fill(preset.color)
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                                .overlay {
                                    if preset == color {
                                        Circle().strokeBorder(DO.accent, lineWidth: 2.5).padding(-4)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Color swatch")
                    }
                    ColorPicker(title, selection: Binding(get: { color.color }, set: { color = RGBAColor($0) }),
                                supportsOpacity: false)
                        .labelsHidden()
                }
                .padding(4)
            }
        }
    }

    static let accents: [RGBAColor] = [
        .init(hex: 0x7CE7C9), .init(hex: 0x7FB2FF), .init(hex: 0xB79CFF), .init(hex: 0xFF8FB1),
        .init(hex: 0xFFC56E), .init(hex: 0xFF6B6B), .white,
    ]
    static let texts: [RGBAColor] = [
        .white, .init(hex: 0xF2F0EA), .init(hex: 0xD9E6FF), .init(hex: 0x1C1C22), .init(hex: 0x2A2440),
    ]
    static let solids: [RGBAColor] = [
        .init(hex: 0x14161C), .init(hex: 0x1D2A5C), .init(hex: 0x3B1F4F), .init(hex: 0x0F3B36),
        .init(hex: 0x5A1E2B), .init(hex: 0xE8E4DA), .init(hex: 0xDDE6F7),
    ]
}
