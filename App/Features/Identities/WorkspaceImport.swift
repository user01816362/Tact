import SwiftUI
import UniformTypeIdentifiers

struct WorkspaceImport: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var picking = false
    @State private var source: URL?
    @State private var confirmedSource: URL?
    @State private var imported: String?

    var body: some View {
        Button("Import folder or Tact ZIP", systemImage: "folder.badge.plus") { picking = true }
            .disabled(confirmedSource != nil || workspace.running != nil || !workspace.parallelReplies.isEmpty)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.zip, .folder]) { result in
                do { source = try result.get() } catch { workspace.issue = error.localizedDescription }
            }
            .confirmationDialog("Import a copy into this workspace?", item: $source, titleVisibility: .visible) { url in
                Button("Import") { confirmedSource = url }
                Button("Cancel", role: .cancel) {}
            } message: { url in
                Text(verbatim: url.lastPathComponent + "\n" + String(localized: "Files including saved memory will be readable by this identity in a new folder. Existing files stay unchanged."))
            }
            .task(id: confirmedSource) {
                guard let source = confirmedSource else { return }
                defer { confirmedSource = nil }
                guard owner.resolve(in: workspace.data) != nil else { return }
                do {
                    imported = try await WorkspaceRestore.restore(source, into: workspace.folder(for: owner))
                    workspace.filesRevision += 1
                } catch { if !Task.isCancelled { workspace.issue = error.localizedDescription } }
            }
        if confirmedSource != nil { ProgressView() }
        if let imported { Text(verbatim: imported).font(.caption).textSelection(.enabled) }
    }
}
