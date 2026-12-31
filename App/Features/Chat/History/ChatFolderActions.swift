import SwiftUI

struct ChatFolderActions: View {
    @Environment(Workspace.self) private var workspace
    let folder: String
    let names: [String]
    let chats: [Conversation]
    @Binding var filter: ChatFilter
    @State private var name = ""
    @State private var renaming = false
    @State private var removing = false

    var body: some View {
        Menu("Manage folder", systemImage: "folder.badge.gearshape") {
            Button("Rename folder", systemImage: "pencil") {
                name = folder
                renaming = true
            }
            Button("Remove folder", systemImage: "folder.badge.minus", role: .destructive) {
                removing = true
            }
        }
        .alert("Rename folder", isPresented: $renaming) {
            TextField("Folder name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Rename") {
                if let clean = ChatFolders.clean(name) { change(to: clean) }
            }
            .disabled(!ChatFolders.available(name, replacing: folder, among: names))
        } message: {
            Text("Use a unique name up to 64 characters.")
        }
        .confirmationDialog("Remove folder?", isPresented: $removing, titleVisibility: .visible) {
            Button("Remove folder", role: .destructive) { change(to: nil) }
        } message: {
            Text("The chats will move to Unfiled. Their messages and files will stay intact.")
        }
    }

    private func change(to next: String?) {
        if workspace.updateFolder(folder, to: next, within: Set(chats.map(\.id))) {
            filter = next.map(ChatFilter.folder) ?? .unfiled
        }
    }
}
