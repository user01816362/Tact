import SwiftUI

struct ChannelHistory: View {
    @Environment(Workspace.self) private var workspace
    let chats: [Conversation]

    var body: some View {
        List {
            ForEach(chats) { chat in
                NavigationLink { ChannelTranscript(id: chat.id) } label: { ConversationRow(chat: chat) }
                    .swipeActions(allowsFullSwipe: false) {
                        if workspace.running != chat.id {
                            Button("Delete", systemImage: "trash", role: .destructive) { workspace.removeChat(chat.id) }
                        }
                    }
            }
        }
        .navigationTitle("Channel history")
    }
}
