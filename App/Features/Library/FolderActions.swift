import SwiftUI

struct FolderActions: View {
    @Environment(Workspace.self) private var workspace
    let directory: URL
    let isAgent: Bool
    @State private var creating = false
    @State private var name = ""

    private var target: URL? {
        guard !name.contains("/"), name.lowercased() != "memory.md" else { return nil }
        if isAgent { return WorkspacePath.resolve(name, under: directory) }
        guard !name.isEmpty, !name.hasPrefix("."), name.utf8.count <= 255,
              !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return directory.appending(path: name)
    }

    var body: some View {
        Button("New folder", systemImage: "folder.badge.plus") {
            name = ""
            creating = true
        }
        .alert("New folder", isPresented: $creating) {
            TextField("Name", text: $name).autocorrectionDisabled()
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                guard let target else { return }
                do {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
                    workspace.filesRevision += 1
                } catch { workspace.issue = error.localizedDescription }
            }
            .disabled(target == nil)
        } message: {
            if isAgent { Text("Use letters A–Z, digits, underscores or hyphens. Dots are allowed after the first character.") }
        }
    }
}

struct WorkspaceFolderRow: View {
    @Environment(Workspace.self) private var workspace
    let file: URL
    let isAgent: Bool
    @State private var confirming = false

    var body: some View {
        NavigationLink {
            List { WorkspaceFiles(directory: file, isAgent: isAgent) }
                .navigationTitle(file.lastPathComponent)
        } label: {
            Label(file.lastPathComponent, systemImage: "folder")
        }
        .swipeActions(allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash", role: .destructive) { confirming = true }
                .disabled(workspace.running != nil)
        }
        .confirmationDialog("Delete folder and contents?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                guard workspace.running == nil else { return }
                do {
                    try FileManager.default.removeItem(at: file)
                    workspace.filesRevision += 1
                } catch { workspace.issue = error.localizedDescription }
            }
        } message: {
            Text(verbatim: file.lastPathComponent)
        }
    }
}
