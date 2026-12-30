import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceImport: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var picking = false
    @State private var source: URL?
    @State private var showConfirmation = false
    @State private var confirmed = false
    @State private var imported: String?

    var body: some View {
        Button("Import folder or Tact ZIP", systemImage: "folder.badge.plus") { picking = true }
            .disabled(confirmed || workspace.running != nil || !workspace.parallelReplies.isEmpty)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.zip, .folder]) { result in
                do { source = try result.get(); showConfirmation = true } catch { workspace.issue = error.localizedDescription }
            }
            .confirmationDialog("Import a copy into this workspace?", isPresented: $showConfirmation, titleVisibility: .visible, presenting: source) { _ in
                Button("Import") { confirmed = true }
                Button("Cancel", role: .cancel) { source = nil }
            } message: { url in
                Text(verbatim: url.lastPathComponent + "\n" + String(localized: "Files including saved memory will be readable by this identity in a new folder. Existing files stay unchanged."))
            }
            .task(id: confirmed) {
                guard confirmed, let source else { return }
                defer { self.source = nil; confirmed = false }
                guard owner.resolve(in: workspace.data) != nil else { return }
                do {
                    imported = try await WorkspaceRestore.restore(source, into: workspace.folder(for: owner))
                    workspace.filesRevision += 1
                } catch { if !Task.isCancelled { workspace.issue = error.localizedDescription } }
            }
        if confirmed { ProgressView() }
        if let imported { Text(verbatim: imported).font(.caption).textSelection(.enabled) }
    }
}
