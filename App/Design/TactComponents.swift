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
                        if entry.id == profiles.current {
                            Label(entry.name, systemImage: "checkmark")
                        } else {
                            Text(entry.name)
                        }
                    }
                }
            }
            Button("Profile and storage settings", systemImage: "gearshape") {
                workspace.presentation = .profileSettings
            }
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Profile: \(profiles.name)")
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

struct AgentMark: View {
    let name: String

    var body: some View {
        Image(systemName: "bubble.left")
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.tint)
            .frame(width: 42, height: 42)
            .background(.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 13))
            .accessibilityLabel(name)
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
