import SwiftUI

struct ProfileSwitcherButton: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Menu {
            Section("Profiles") {
                ForEach(profiles.entries) { entry in
                    Button {
                        profiles.select(entry.id)
                    } label: {
                        let status = profiles.status(entry.id)
                        Label {
                            if status.isEmpty { Text(entry.name) }
                            else { Text("\(entry.name) · \(status)") }
                        } icon: {
                            if entry.id == profiles.current { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
            Button("Provider and model", systemImage: "cpu") {
                workspace.presentation = .providerSettings
            }
            Button("Settings", systemImage: "gearshape") {
                workspace.presentation = .profileSettings
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Profile, \(profiles.name)")
        .accessibilityHint("Switch profile or open profile settings")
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
        Label(title, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(tint)
            .labelStyle(.titleAndIcon)
    }
}
