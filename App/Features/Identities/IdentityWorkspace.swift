import SwiftUI

struct IdentityWorkspace: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity

    var body: some View {
        if let identity = owner.resolve(in: workspace.data) {
            List {
                WorkspaceFiles(directory: workspace.folder(for: owner), isAgent: true)
            }
            .browserLauncher(storeID: identity.id)
            .navigationTitle(identity.name)
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
            .refreshable { workspace.filesRevision += 1 }
        }
    }
}
