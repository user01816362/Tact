import SwiftUI

struct ConnectionsView: View {
    let agent: Agent

    var body: some View {
        List {
            Section {
                NavigationLink {
                    TelegramBot(agent: agent)
                } label: {
                    Label("Telegram bot", systemImage: "paperplane")
                }
            } header: {
                Text(agent.name)
            } footer: {
                Text("Keep the connection open to receive messages.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Connections")
    }
}
