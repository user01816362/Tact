import SwiftUI

struct ProfileSwitcherButton: View {
    @Environment(Profiles.self) private var profiles

    var body: some View {
        Menu {
            Section("Profiles") {
                ForEach(profiles.entries) { entry in
                    Button {
                        profiles.select(entry.id)
                    } label: {
                        let status = DisplayText.label(profiles.status(entry.id))
                        Label {
                            if status.isEmpty { Text(entry.name) }
                            else { Text("\(entry.name) · \(status)") }
                        } icon: {
                            if entry.id == profiles.current { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Profile, \(profiles.name)")
        .accessibilityHint("Switch profiles")
    }
}

struct TactContentWidth: ViewModifier {
    var maximum: CGFloat = 920

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: maximum)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    func tactContentWidth(_ maximum: CGFloat = 920) -> some View {
        modifier(TactContentWidth(maximum: maximum))
    }
}

struct StatusLabel: View {
    let title: String
    let symbol: String
    var tint: Color = .secondary

    var body: some View {
        Label(DisplayText.label(title), systemImage: symbol)
            .font(.caption)
            .foregroundStyle(tint)
            .labelStyle(.titleAndIcon)
    }
}

extension View {
    func tactPrimaryAction() -> some View {
        buttonStyle(.glassProminent)
            .tint(Color(uiColor: .label))
            .foregroundStyle(Color(uiColor: .systemBackground))
    }
}
