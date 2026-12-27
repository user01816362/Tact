import SwiftUI

struct NewChatOptions: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Menu {
                ForEach(workspace.data.agents) { agent in
                    Button {
                        workspace.start(agent)
                    } label: {
                        if agent.id == workspace.chatAgent.id {
                            Label(agent.name, systemImage: "checkmark")
                        } else {
                            Text(agent.name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    AgentMark(agent: workspace.chatAgent, size: 44)
                    Text(workspace.chatAgent.name).font(.title2.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
            }
            .accessibilityLabel("Choose agent, \(workspace.chatAgent.name)")

            Button {
                workspace.presentation = .providerSettings
            } label: {
                Label(workspace.data.provider.model, systemImage: "cpu")
                    .font(.subheadline)
                    .frame(minHeight: 44)
            }
            .accessibilityHint("Change provider or model")

            let recent = workspace.data.chats.lazy.filter { $0.bot != true && !$0.turns.isEmpty }.prefix(3)
            if !recent.isEmpty {
                Divider().padding(.vertical, 8)
                Text("Continue a conversation").font(.headline)
                ForEach(Array(recent)) { chat in
                    Button { workspace.openChat(chat.id) } label: {
                        ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
