import SwiftUI

struct ActivityView: View {
    @Environment(Workspace.self) private var workspace

    private var chatActivity: [ChatActivity] {
        workspace.data.chats.flatMap { chat in
            chat.turns.reversed().map { ChatActivity(chat: chat, turn: $0) }
        }
    }

    private var hasActivity: Bool {
        !chatActivity.isEmpty || !(workspace.data.rooms ?? []).contains { !$0.messages.isEmpty }
    }

    var body: some View {
        NavigationStack {
            List {
                if let running = workspace.running {
                    Section("In progress") {
                        if let chat = workspace.data.chats.first(where: { $0.id == running }),
                           let turn = chat.turns.last {
                            ActivityTurnRow(chat: chat, turn: turn, isCurrent: true)
                        } else if let room = workspace.data.rooms?.first(where: { $0.id == running }),
                                  let message = room.messages.last {
                            NavigationLink {
                                GroupChat(id: room.id)
                            } label: {
                                GroupActivityRow(room: room, message: message)
                            }
                        }
                    }
                }

                let rooms = workspace.data.rooms ?? []
                if rooms.contains(where: { !$0.messages.isEmpty }) {
                    Section("Groups") {
                        ForEach(rooms.filter { !$0.messages.isEmpty }) { room in
                            if let last = room.messages.last {
                                NavigationLink {
                                    GroupChat(id: room.id)
                                } label: {
                                    GroupActivityRow(room: room, message: last)
                                }
                            }
                        }
                    }
                }

                if !chatActivity.isEmpty {
                    Section("Agent activity") {
                        ForEach(chatActivity) { item in
                            Button {
                                workspace.selected = item.chat.id
                                workspace.draft = ""
                                workspace.tab = 0
                            } label: {
                                ActivityTurnRow(
                                    chat: item.chat,
                                    turn: item.turn,
                                    isCurrent: workspace.running == item.chat.id && item.turn.id == item.chat.turns.last?.id
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !hasActivity {
                    ContentUnavailableView(
                        "No activity",
                        systemImage: "clock",
                        description: Text("Agent runs and group messages will appear here.")
                    )
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Activity")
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

private struct ChatActivity: Identifiable {
    let chat: Conversation
    let turn: Turn
    var id: UUID { turn.id }
}

private struct ActivityTurnRow: View {
    let chat: Conversation
    let turn: Turn
    var isCurrent = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(turn.prompt)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(2)
            HStack(spacing: 6) {
                Text(chat.agent.name)
                Text("·")
                Text(turn.model)
                Text("·")
                Text(turn.status)
            }
            .font(.caption)
            .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            Text(turn.date, style: .relative)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5)
    }
}

private struct GroupActivityRow: View {
    let room: BotRoom
    let message: RoomMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(room.name)
                .font(.headline)
                .foregroundStyle(.primary)
            Text("\(message.speaker) · \(message.body)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text("\(message.state) · \(message.date, style: .relative)")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5)
    }
}
