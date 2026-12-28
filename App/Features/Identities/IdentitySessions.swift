import SwiftUI

struct IdentitySessions: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var search = ""

    var body: some View {
        let chats = workspace.data.chats.filter { owner.owns($0) }
        let channels = workspace.data.chats.filter { $0.isChannel && $0.agent.id == owner.id }
        let results = chats.filter {
            search.isEmpty || $0.turns.contains { $0.prompt.localizedStandardContains(search) || $0.reply.localizedStandardContains(search) }
        }
        List {
            if search.isEmpty {
                Section("Saved activity") {
                    UsageRows(counts: Usage(workspace.data).agents[owner.id] ?? Usage.Counts())
                }
                if !channels.isEmpty {
                    NavigationLink("Channel history") { ChannelHistory(chats: channels) }
                }
            }
            Section("History") {
                if results.isEmpty { Text("No conversations").foregroundStyle(.secondary) }
                ForEach(results) { chat in
                    Button {
                        workspace.presentation = nil
                        if owner.isBot {
                            workspace.botPath = [.chat(owner.id, session: chat.id)]
                            workspace.tab = .bots
                        } else {
                            workspace.openChat(chat.id)
                        }
                    } label: {
                        ConversationRow(chat: chat, draft: workspace.drafts[chat.id])
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle("Chats and usage")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search conversations")
    }
}
