import SwiftUI

struct ChatTitle: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Button {
            workspace.presentation = .chooseAgent
        } label: {
            HStack(spacing: 4) {
                Text(workspace.chatAgent.name).font(.headline)
                Image(systemName: "chevron.down").font(.caption2)
            }
            .lineLimit(1)
            .foregroundStyle(.primary)
        }
        .accessibilityHint("Choose an agent")
    }
}

struct NewChatOptions: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        let recent = workspace.data.chats.lazy.filter { !$0.isBot && !$0.turns.isEmpty }.prefix(3)
        if recent.isEmpty && workspace.data.skippedSetup != true && workspace.data.chats.isEmpty {
            FirstChatGuide()
        } else if workspace.data.connections.isEmpty {
            ContentUnavailableView {
                Label("Connect a provider", systemImage: "bubble.left.and.bubble.right")
            } description: {
                Text("Add your API key and choose a model. You can write a draft before connecting.")
            } actions: {
                Button("Add provider") { workspace.presentation = .providerSettings }
                    .tactPrimaryAction()
                    .disabled(workspace.running != nil)
            }
        } else if !recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Recent chats").font(.headline)
                ForEach(Array(recent)) { chat in
                    Button { workspace.openChat(chat.id) } label: {
                        ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            ContentUnavailableView {
                Label(workspace.chatAgent.name, systemImage: "bubble.left")
            } description: {
                Text("Type a message, use / for commands or @ to chat with a bot.")
            }
        }
    }
}
