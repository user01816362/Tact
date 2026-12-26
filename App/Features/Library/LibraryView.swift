import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @Environment(Workspace.self) private var workspace
    @State private var importing = false

    @State private var page: URL?

    var body: some View {
        NavigationStack {
            List {
                BrowserSection(destination: $page)
                WorkspaceFiles(directory: workspace.documents, isAgent: false)
            }
            .browserDestination($page, storeID: workspace.profile)
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ProfileSwitcherButton() }
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button("Import file", systemImage: "plus") { importing = true }
                }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
            .refreshable { workspace.filesRevision += 1 }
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
