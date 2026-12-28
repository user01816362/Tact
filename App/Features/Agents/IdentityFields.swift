import SwiftUI

struct AgentIdentitySection: View {
    @Binding var agent: Agent
    var title: LocalizedStringKey = "Agent"

    private let symbols: [(name: LocalizedStringKey, image: String)] = [
        ("Writing", "pencil"), ("Code", "chevron.left.forwardslash.chevron.right"),
        ("Research", "magnifyingglass"), ("Files", "folder"), ("Web", "globe"),
        ("Calendar", "calendar"), ("Tasks", "checklist"), ("Data", "chart.bar"),
        ("Automation", "gearshape.2"), ("Messages", "bubble.left.and.bubble.right"), ("Chat", "text.bubble.fill")
    ]

    var body: some View {
        Section(title) {
            HStack(spacing: 12) {
                AgentMark(agent: agent)
                TextField("Name", text: $agent.name)
                    .textContentType(.nickname)
            }
            Picker("Icon", selection: $agent.symbol) {
                Text("Initials").tag(nil as String?)
                ForEach(symbols, id: \.image) { symbol in
                    Label(symbol.name, systemImage: symbol.image).tag(Optional(symbol.image))
                }
            }
            Picker("Color", selection: $agent.accent) {
                ForEach(AgentAccent.allCases, id: \.self) { accent in
                    Label {
                        Text(DisplayText.label(accent.rawValue.capitalized))
                    } icon: {
                        Image(systemName: "circle.fill")
                            .foregroundStyle(AgentAccent.color(for: accent.rawValue))
                    }
                    .tag(accent == .blue ? nil : Optional(accent.rawValue))
                }
            }
        }
        Section("Instructions") {
            TextField("Instructions", text: $agent.instructions, axis: .vertical)
                .lineLimit(5...12)
        }
    }
}

struct AgentPermissionSection: View {
    @Binding var agent: Agent

    private var description: String {
        switch agent.access ?? .off {
        case .off: return "The agent can chat without using device tools."
        case .ask: return "The agent pauses so you can review each tool request."
        case .automatic: return "The agent can use tools and delegate model requests without pausing for approval."
        }
    }

    var body: some View {
        Section("Tool access") {
            Picker("Permission", selection: Binding(
                get: { agent.access ?? .off },
                set: { agent.access = $0 }
            )) {
                ForEach(Access.allCases, id: \.self) { access in
                    Text(DisplayText.label(access.rawValue)).tag(access)
                }
            }
            .pickerStyle(.navigationLink)
            Text(DisplayText.label(description))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if (agent.access ?? .off) != .off {
            Section {
                ForEach(ToolSpec.available) { tool in
                    Toggle(DisplayText.label(tool.title), isOn: Binding(
                        get: { agent.disabledTools?.contains(tool.id) != true },
                        set: { allowed in
                            var disabled = agent.disabledTools ?? []
                            if allowed { disabled.remove(tool.id) } else { disabled.insert(tool.id) }
                            agent.disabledTools = disabled
                        }
                    ))
                }
            } header: {
                Text("Allowed tools")
            } footer: {
                Text("Restrictions apply to existing chats. Start a new chat to use newly granted tools.")
            }
        }
    }
}
