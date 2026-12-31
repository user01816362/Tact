import SwiftUI

struct BotSessions: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    let id: UUID
    @Binding var selection: UUID?

    var body: some View {
        NavigationStack {
            let sessions = workspace.data.sessions(for: id).filter { chat in
                query.isEmpty || chat.turns.contains {
                    $0.prompt.localizedCaseInsensitiveContains(query) || $0.reply.localizedCaseInsensitiveContains(query)
                }
            }
            List {
                ForEach(sessions) { chat in
                    Button {
                        selection = chat.id
                        dismiss()
                    } label: {
                        ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
                    }
                    .buttonStyle(.plain)
                    .swipeActions(allowsFullSwipe: false) {
                        if !workspace.activeRun(chat.id) {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                workspace.removeChat(chat.id)
                                if selection == chat.id, !workspace.data.chats.contains(where: { $0.id == chat.id }) {
                                    selection = nil
                                }
                            }
                        }
                    }
                }
            }
            .overlay {
                if sessions.isEmpty {
                    if query.isEmpty { ContentUnavailableView("No chats yet", systemImage: "bubble.left") }
                    else { ContentUnavailableView.search(text: query) }
                }
            }
            .searchable(text: $query)
            .navigationTitle("Chat history")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
