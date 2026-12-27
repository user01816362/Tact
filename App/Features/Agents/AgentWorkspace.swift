import SwiftUI

struct AgentWorkspace: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent
    var showsConnections = true

    @State private var page: URL?

    var body: some View {
        List {
            if showsConnections {
                NavigationLink {
                    ConnectionsView(agent: agent)
                } label: {
                    Label("Connections", systemImage: "link")
                }
            }
            BrowserSection(destination: $page)
            WorkspaceFiles(directory: AgentTools(id: agent.id, base: workspace.root).root, isAgent: true)
        }
        .browserDestination($page, storeID: agent.id)
        .navigationTitle(agent.name)
        .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        .refreshable { workspace.filesRevision += 1 }
    }
}
