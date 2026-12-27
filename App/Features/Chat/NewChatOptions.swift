import SwiftUI

struct ChatTitle: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Menu {
            Section("Start a chat") {
                ForEach(workspace.data.agents) { agent in
                    Button { workspace.start(agent) } label: {
                        if agent.id == workspace.chatAgent.id { Label(agent.name, systemImage: "checkmark") }
                        else { Text(agent.name) }
                    }
                }
            }
            Button("Provider and model", systemImage: "cpu") { workspace.presentation = .providerSettings }
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text(workspace.chatAgent.name).font(.headline)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                Text(workspace.data.provider.model).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .foregroundStyle(.primary)
        }
        .accessibilityHint("Choose an agent or change the provider")
    }
}

struct NewChatOptions: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        let recent = workspace.data.chats.lazy.filter { !$0.isBot && !$0.turns.isEmpty }.prefix(3)
        if !recent.isEmpty {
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
            Button("Choose model", systemImage: "cpu") { workspace.presentation = .providerSettings }
                .buttonStyle(.glass)
        }
    }
}
