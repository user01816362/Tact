import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @State private var importing = false

    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    WorkspaceDirectory()
                } label: {
                    Label("Workspaces", systemImage: "folder")
                }
                WorkspaceFiles(directory: workspace.documents, isAgent: false)
            }
            .browserLauncher(storeID: workspace.profile)
            .navigationTitle("Library")
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { workspace.presentation = .profileSettings }
                }
                ToolbarItem(placement: profiles.primaryActionPlacement) {
                    Menu("Add file", systemImage: "plus") {
                        Button("Import file", systemImage: "square.and.arrow.down") { importing = true }
                        Button("New Swift file", systemImage: "swift") { creating = true }
                    }
                }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
            .refreshable { workspace.filesRevision += 1 }
            .sheet(isPresented: $creating) {
                SwiftEditor(directory: workspace.documents)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
                do {
                    let url = try result.get()
                    guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                    defer { url.stopAccessingSecurityScopedResource() }
                    try FileManager.default.copyItem(
                        at: url,
                        to: workspace.documents.appending(path: url.lastPathComponent)
                    )
                    workspace.filesRevision += 1
                } catch {
                    workspace.issue = error.localizedDescription
                }
            }
        }
    }
}
