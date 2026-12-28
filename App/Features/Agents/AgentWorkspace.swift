import SwiftUI

struct AgentWorkspace: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent
    var showsConnections = true


    var body: some View {
        List {
            if showsConnections {
                NavigationLink {
                    PluginsView(id: agent.id)
                } label: {
                    Label("Plugins", systemImage: "puzzlepiece.extension")
                }
            }
            WorkspaceFiles(directory: AgentTools(id: agent.id, base: workspace.root).root, isAgent: true)
        }
        .browserLauncher(storeID: agent.id)
        .navigationTitle(agent.name)
        .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        .refreshable { workspace.filesRevision += 1 }
    }
}
