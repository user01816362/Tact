import SwiftUI

struct WorkspaceStorageSection: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var inventory: StorageInventory?
    @State private var failed = false

    private struct Scan: Equatable {
        let folder: URL
        let revision: Int
    }

    var body: some View {
        let folder = workspace.folder(for: owner)
        Section {
            NavigationLink {
                IdentityWorkspace(owner: owner)
            } label: {
                Label("Files, memory and browser", systemImage: "folder")
            }
            NavigationLink("Export workspace") { WorkspaceExportView(owner: owner) }
            NavigationLink("Local Linux") { GuestConsole(owner: owner) }
            NavigationLink("Offline Git") { OfflineGitView(owner: owner) }
            WorkspaceImport(owner: owner)
            if failed {
                Text("Storage unavailable").foregroundStyle(.secondary)
            } else {
                WorkspaceStorageRows(inventory: inventory)
            }
        } header: {
            Text("Workspace")
        } footer: {
            Text("Folder size includes saved memory and system images. Chats, attachments and browser data are stored separately.")
        }
        .task(id: Scan(folder: folder, revision: workspace.filesRevision)) {
            failed = false
            inventory = nil
            let result = try? await StorageInventory.scan([folder])
            guard !Task.isCancelled else { return }
            inventory = result?[folder]
            failed = inventory == nil
        }
    }
}

struct WorkspaceStorageRows: View {
    let inventory: StorageInventory?

    var body: some View {
        LabeledContent("Files and memory", value: inventory?.total.formatted(.byteCount(style: .file))
                       ?? String(localized: "Calculating…"))
        if let inventory {
            LabeledContent("Memory", value: inventory.memory.formatted(.byteCount(style: .file)))
            LabeledContent("System images", value: inventory.images.formatted(.byteCount(style: .file)))
        }
    }
}
