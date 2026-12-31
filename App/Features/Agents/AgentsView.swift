import SwiftUI

struct AgentsView: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @State private var creating = false
    @State private var query = ""

    var body: some View {
        NavigationStack {
            AgentList(query: query, choosing: false)
                .searchable(text: $query, prompt: "Search agents")
                .navigationTitle("Agents")
                .toolbar {
                    WorkToolbar()
                    ToolbarItem(placement: profiles.primaryActionPlacement) {
                        Button("Add agent", systemImage: "plus") { creating = true }
                    }
                }
                .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
                .sheet(isPresented: $creating) {
                    AgentEditor(agent: Agent(name: "", instructions: ""))
                }
        }
    }
}

struct AgentChooser: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        AgentList(query: query, choosing: true)
            .searchable(text: $query, prompt: "Search agents")
            .navigationTitle("Choose an agent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
    }
}

private struct AgentList: View {
    @Environment(Workspace.self) private var workspace
    @State private var profile: Identity?
    let query: String
    let choosing: Bool

    var body: some View {
        let matches = workspace.data.agents.filter {
            query.isEmpty || $0.name.localizedStandardContains(query) || $0.role?.localizedStandardContains(query) == true
        }
        List(matches) { agent in
            HStack(spacing: 12) {
                Button {
                    workspace.start(agent)
                    if choosing { workspace.presentation = nil }
                } label: {
                    HStack(spacing: 12) {
                        AgentMark(agent: agent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: agent.name).font(.headline)
                            if let role = agent.role, !role.isEmpty {
                                Text(verbatim: role).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Text(DisplayText.label((agent.access ?? .off).rawValue))
                                .font(.caption)
                                .foregroundStyle(agent.access == .automatic ? Color.orange : .secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if choosing && workspace.chatAgent.id == agent.id {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Start a conversation with this agent")
                Button("Agent profile", systemImage: "info.circle") {
                    if choosing { profile = .agent(agent.id) }
                    else { workspace.presentation = .identity(.agent(agent.id)) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .frame(minWidth: 44, minHeight: 44)
            }
            .padding(.vertical, 4)
        }
        .navigationDestination(item: $profile) { IdentityProfile(owner: $0) }
        .overlay {
            if matches.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }
}
