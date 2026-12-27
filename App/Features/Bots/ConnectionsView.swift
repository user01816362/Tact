import SwiftUI

struct ConnectionsView: View {
    let agent: Agent

    var body: some View {
        List {
            Section {
                NavigationLink {
                    TelegramBot(agent: agent)
                } label: {
                    Label("Telegram", systemImage: "paperplane")
                }
            } header: {
                Text(agent.name)
            } footer: {
                Text("Optional. Private chats work without a channel. Keep the connection open to receive channel messages.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Channels")
    }
}
