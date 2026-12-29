import SwiftUI

struct ToolAccessView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity

    var body: some View {
        if let agent = owner.resolve(in: workspace.data) {
            Form {
                AgentPermissionSection(isBot: owner.isBot, agent: Binding(
                    get: { owner.resolve(in: workspace.data) ?? agent },
                    set: { workspace.saveToolAccess($0) }
                ))
            }
            .navigationTitle("Tool access")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct AgentPermissionSection: View {
    var isBot = false
    @Binding var agent: Agent

    private var description: String {
        switch agent.access ?? .off {
        case .off: return "The agent can chat without using device tools."
        case .plan: return "Review reads of files and memory. Changes, delegation and plugins are disabled."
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
            if agent.access != .plan {
                Section {
                    ForEach(ToolSpec.team.filter { isBot || $0.id == "create_bot" }) { tool in
                        Toggle(DisplayText.label(tool.title), isOn: Binding(
                            get: { agent.teamGrants?.contains(tool.id) == true },
                            set: { enabled in
                                var grants = agent.teamGrants ?? []
                                if enabled { grants.insert(tool.id) } else { grants.remove(tool.id) }
                                agent.teamGrants = grants
                            }
                        ))
                    }
                } header: {
                    Text("Team permissions")
                } footer: {
                    Text("Private chats only. Leaders can see directory and inbox previews when allowed. Inviting a bot shares earlier messages. YOLO skips review.")
                }
            }
            Section {
                ForEach(ToolSpec.available.filter { agent.access != .plan || ToolSpec.planning.contains($0.id) }) { tool in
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
