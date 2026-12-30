import SwiftUI

struct WorkspaceDirectory: View {
    @Environment(Workspace.self) private var workspace
    @State private var search = ""

    var body: some View {
        List {
            let bots = matching(workspace.data.botIdentities)
            let agents = matching(workspace.data.agents)
            if bots.isEmpty && agents.isEmpty {
                Text("No results").foregroundStyle(.secondary)
            }
            owners(bots, bots: true)
            owners(agents, bots: false)
        }
        .navigationTitle("Workspaces")
        .searchable(text: $search, prompt: "Search agents and bots")
        .refreshable { workspace.filesRevision += 1 }
    }

    private func matching(_ agents: [Agent]) -> [Agent] {
        agents.filter { search.isEmpty || $0.name.localizedStandardContains(search) }
    }

    @ViewBuilder
    private func owners(_ matches: [Agent], bots: Bool) -> some View {
        if !matches.isEmpty {
            Section {
                ForEach(matches) { agent in
                    NavigationLink {
                        IdentityWorkspace(owner: bots ? .bot(agent.id) : .agent(agent.id))
                    } label: {
                        HStack {
                            AgentMark(agent: agent, size: 32)
                            Text(verbatim: agent.name)
                        }
                    }
                }
            } header: {
                if bots { Text("Bots") } else { Text("Agents") }
            }
        }
    }
}
