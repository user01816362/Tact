import SwiftUI

struct BotsView: View {
    @Environment(Workspace.self) private var workspace

    private var botChats: [Conversation] {
        workspace.data.chats.filter { $0.bot == true && !$0.turns.isEmpty }
    }

    var body: some View {
        NavigationStack {
            List {
                GroupPicker()

                Section {
                    ForEach(workspace.data.agents) { agent in
                        NavigationLink {
                            ConnectionsView(agent: agent)
                        } label: {
                            Label(agent.name, systemImage: "link")
                        }
                    }
                } header: {
                    Text("Connections")
                } footer: {
                    Text("Connections are configured per agent and stay inside this profile.")
                }

                Section("Bot conversations") {
                    if botChats.isEmpty {
                        ContentUnavailableView(
                            "No bot conversations",
                            systemImage: "bubble.left.and.bubble.right",
                            description: Text("Conversations started by connected bots will appear here.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(botChats) { chat in
                            Button {
                                workspace.selected = chat.id
                                workspace.draft = ""
                                workspace.tab = 0
                            } label: {
                                BotConversationRow(chat: chat)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Bots")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherButton()
                }
                ToolbarOverflowMenu {
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        }
    }
}

private struct BotConversationRow: View {
    let chat: Conversation

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(chat.agent.name)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(chat.title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 4)
    }
}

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
                Text("Each connection uses its own bot credentials and agent conversation history.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Connections")
    }
}
