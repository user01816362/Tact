import SwiftUI

struct HistoryView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var matches: [Conversation] {
        workspace.data.chats.filter { chat in
            chat.bot != true && (!chat.turns.isEmpty || workspace.drafts[chat.id] != nil)
                && (search.isEmpty || chat.agent.name.localizedCaseInsensitiveContains(search)
                || workspace.drafts[chat.id]?.localizedCaseInsensitiveContains(search) == true
                || chat.turns.contains { $0.prompt.localizedCaseInsensitiveContains(search) || $0.reply.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        NavigationStack {
            let results = matches
            List {
                ForEach(results) { chat in
                    Button {
                        workspace.openChat(chat.id)
                        dismiss()
                    } label: {
                        ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        if workspace.running != chat.id {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                workspace.removeChat(chat.id)
                            }
                        }
                    }
                }
            }
            .overlay {
                if results.isEmpty {
                    if search.isEmpty {
                        ContentUnavailableView("No conversations", systemImage: "bubble.left")
                    } else {
                        ContentUnavailableView.search(text: search)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $search, prompt: "Search conversations")
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
