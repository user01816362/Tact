import SwiftUI

struct ConnectionsView: View {
    let agent: Agent

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ChannelSettings(agent: agent)
                } label: {
                    Label("Telegram", systemImage: "paperplane")
                }
            } header: {
                Text(agent.name)
            } footer: {
                Text("Optional. Private chats work without a channel.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Channels")
    }
}
