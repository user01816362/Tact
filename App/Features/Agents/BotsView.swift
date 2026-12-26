import SwiftUI

struct BotsView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        NavigationStack {
            List {
                GroupPicker()
                Section("Connections") {
                    ForEach(workspace.data.agents) { agent in
                        NavigationLink(agent.name) { ConnectionsView(agent: agent) }
                    }
                }
                Section("Bot conversations") {
                    ForEach(workspace.data.chats.filter { $0.bot == true }) { chat in
                        Button {
                            workspace.selected = chat.id
                            workspace.draft = ""
                            workspace.tab = 0
                        } label: {
                            VStack(alignment: .leading) {
                                Text(chat.agent.name).font(.headline)
                                Text(chat.title).lineLimit(2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Bots")
        }
    }
}

struct ConnectionsView: View {
    let agent: Agent
    var body: some View {
        List {
            NavigationLink("Telegram") { TelegramBot(agent: agent) }
        }.navigationTitle("Connections")
    }
}
