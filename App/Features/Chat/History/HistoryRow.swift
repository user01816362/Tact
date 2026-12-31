import SwiftUI

struct HistoryRow: View {
    @Environment(Workspace.self) private var workspace
    let chat: Conversation
    let names: [String]
    let open: () -> Void
    let newFolder: () -> Void
    let removed: () -> Void

    var body: some View {
        HStack {
            Button(action: open) {
                ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
            }
            .buttonStyle(.plain)
            Menu("Organize chat", systemImage: "ellipsis.circle") {
                pin
                Button(chat.favorite == true ? String(localized: "Remove from favorites") : String(localized: "Add to favorites"),
                       systemImage: chat.favorite == true ? "star.slash" : "star") {
                    workspace.organize(chat.id) { $0.favorite = $0.favorite != true }
                }
                Menu("Move to folder", systemImage: "folder") {
                    Button("New folder", systemImage: "folder.badge.plus", action: newFolder)
                    if chat.folder != nil {
                        Button("Remove from folder") { workspace.organize(chat.id) { $0.folder = nil } }
                    }
                    ForEach(names, id: \.self) { name in
                        Button(name) { workspace.organize(chat.id) { $0.folder = name } }
                            .disabled(chat.folder == name)
                    }
                }
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) { pin.tint(.orange) }
        .swipeActions(allowsFullSwipe: false) {
            if !workspace.activeRun(chat.id) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    workspace.removeChat(chat.id)
                    if !workspace.data.chats.contains(where: { $0.id == chat.id }) { removed() }
                }
            }
        }
    }

    private var pin: some View {
        Button(chat.pinned == true ? String(localized: "Unpin") : String(localized: "Pin"),
               systemImage: chat.pinned == true ? "pin.slash" : "pin") {
            workspace.organize(chat.id) { $0.pinned = $0.pinned != true }
        }
    }
}
