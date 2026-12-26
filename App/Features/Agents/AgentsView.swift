import SwiftUI

struct AgentsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var editor: Agent?
    @State private var workspaceAgent: Agent?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(workspace.data.agents) { agent in
                        AgentRow(
                            agent: agent,
                            onStart: { workspace.start(agent) },
                            onEdit: { editor = agent },
                            onWorkspace: { workspaceAgent = agent }
                        )
                    }
                } header: {
                    Text("Your agents")
                } footer: {
                    Text("Each agent keeps its own instructions, files, and memory in this profile.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationDestination(item: $workspaceAgent) { agent in
                AgentWorkspace(agent: agent)
            }
            .navigationTitle("Agents")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherButton()
                }
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button("Add agent", systemImage: "plus") {
                        editor = Agent(name: "", instructions: "")
                    }
                }
                ToolbarOverflowMenu {
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
            .sheet(item: $editor) { agent in
                AgentEditor(agent: agent)
            }
        }
    }
}

private struct AgentRow: View {
    let agent: Agent
    let onStart: () -> Void
    let onEdit: () -> Void
    let onWorkspace: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            Button(action: onStart) {
                HStack(alignment: .top, spacing: 13) {
                    AgentMark(name: agent.name)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(agent.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(agent.instructions)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                        Text(agent.access?.rawValue ?? Access.off.rawValue)
                            .font(.caption)
                            .foregroundStyle(agent.access == .automatic ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Start a conversation with this agent")

            Menu {
                Button("Files, memory, and connections", systemImage: "folder") {
                    onWorkspace()
                }
                Button("Edit agent", systemImage: "pencil") {
                    onEdit()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .frame(width: 36, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(agent.name)")
        }
        .padding(.vertical, 8)
    }
}

private struct AgentEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var agent: Agent

    var body: some View {
        NavigationStack {
            Form {
                AgentIdentitySection(agent: $agent)
                AgentPermissionSection(agent: $agent)
            }
            .navigationTitle(agent.name.isEmpty ? "New agent" : "Edit agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let index = workspace.data.agents.firstIndex(where: { $0.id == agent.id }) {
                            workspace.data.agents[index] = agent
                        } else {
                            workspace.data.agents.append(agent)
                        }
                        workspace.save()
                        dismiss()
                    }
                    .disabled(agent.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || agent.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

}

private struct AgentIdentitySection: View {
    @Binding var agent: Agent

    var body: some View {
        Section("Agent") {
            TextField("Name", text: $agent.name)
                .textContentType(.nickname)
            TextField("Instructions", text: $agent.instructions, axis: .vertical)
                .lineLimit(5...12)
        }
    }
}

private struct AgentPermissionSection: View {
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
                    Text(access.rawValue).tag(access)
                }
            }
            .pickerStyle(.navigationLink)
            Text(description)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
