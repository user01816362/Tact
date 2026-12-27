import SwiftUI

struct BotsView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        let chats = workspace.data.chats.filter { $0.bot == true && !$0.turns.isEmpty }
        NavigationStack {
            List {
                GroupPicker()
                if !chats.isEmpty {
                    Section("Conversations") {
                        ForEach(chats) { chat in
                            NavigationLink {
                                BotTranscript(id: chat.id)
                            } label: {
                                ConversationRow(chat: chat)
                            }
                            .swipeActions(allowsFullSwipe: false) {
                                if workspace.running != chat.id {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        workspace.removeChat(chat.id)
                                    }
                                }
                            }
                        }
                    }
                }
                Section {
                    ForEach(workspace.data.agents) { agent in
                        NavigationLink {
                            ConnectionsView(agent: agent)
                        } label: {
                            HStack(spacing: 12) {
                                AgentMark(agent: agent, size: 34)
                                Text(agent.name)
                            }
                        }
                    }
                } header: {
                    Text("Connections")
                } footer: {
                    Text("Choose an agent to connect a messaging account.")
                }
            }
            .navigationTitle("Bots")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { ProfileSwitcherButton() }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        }
    }
}

struct BotTranscript: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID

    var body: some View {
        if let chat = workspace.data.chats.first(where: { $0.id == id && $0.bot == true }) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(chat.turns) { turn in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(turn.date, format: .dateTime.month().day().hour().minute())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(verbatim: turn.prompt)
                                .textSelection(.enabled)
                            Divider()
                            HStack {
                                AgentMark(agent: chat.agent, size: 30)
                                Text(chat.agent.name).font(.headline)
                                Spacer()
                                if !turn.reply.isEmpty && turn.status != "Running" {
                                    CopyTextButton(value: turn.reply, title: "Copy response")
                                        .labelStyle(.iconOnly).foregroundStyle(.secondary)
                                }
                            }
                            TurnResponse(turn: turn)
                            if let delivery = turn.delivery {
                                Label(delivery, systemImage: delivery == "Sent" ? "checkmark" : "exclamationmark.circle")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding()
                .tactContentWidth(880)
            }
            .transcriptScroll()
            .navigationTitle("Bot conversation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if workspace.running == id {
                    Button("Stop", systemImage: "stop.fill") { workspace.stop() }
                }
            }
        } else {
            ContentUnavailableView("Conversation unavailable", systemImage: "bubble.left")
        }
    }
}
