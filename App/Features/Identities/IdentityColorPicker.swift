import SwiftUI

struct IdentityColorPicker: View {
    @Environment(\.self) private var environment
    @Binding var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Color").font(.subheadline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 4)], spacing: 4) {
                swatch(nil, label: String(localized: "Default"))
                ForEach(AgentAccent.allCases, id: \.self) { accent in
                    swatch(accent.rawValue, label: DisplayText.label(accent.rawValue.capitalized))
                }
            }
            ColorPicker("Custom color", selection: Binding(
                get: { AgentAccent.color(for: selection) },
                set: { color in
                    let rgb = color.resolve(in: environment)
                    func channel(_ value: Float) -> Int { Int((min(1, max(0, value)) * 255).rounded()) }
                    selection = String(format: "#%02X%02X%02X", channel(rgb.red), channel(rgb.green), channel(rgb.blue))
                }
            ), supportsOpacity: false)
        }
        .padding(.vertical, 4)
    }

    private func swatch(_ value: String?, label: String) -> some View {
        Button {
            selection = value
        } label: {
            ZStack {
                Circle().fill(AgentAccent.color(for: value)).frame(width: 28, height: 28)
                    .overlay { Circle().stroke(.primary.opacity(0.2)) }
                if selection == value { Circle().stroke(.primary, lineWidth: 2).frame(width: 36, height: 36) }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selection == value ? .isSelected : [])
    }
}
