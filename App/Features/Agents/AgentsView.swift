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
                    AgentMark(agent: agent)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(agent.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text(agent.instructions)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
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
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Options for \(agent.name)")
        }
        .padding(.vertical, 8)
    }
}
