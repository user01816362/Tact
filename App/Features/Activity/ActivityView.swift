import SwiftUI

struct ActivityView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        NavigationStack {
            List {
                ForEach(workspace.data.rooms ?? []) { room in
                    if let last = room.messages.last {
                        NavigationLink {
                            GroupChat(id: room.id)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(room.name)
                                Text("\(last.speaker) · \(last.state)").font(.caption)
                            }
                        }
                    }
                }
                ForEach(workspace.data.chats) { chat in
                    ForEach(chat.turns.reversed()) { turn in
                        Button {
                            workspace.selected = chat.id
                            workspace.draft = ""
                            workspace.tab = 0
                        } label: {
                            VStack(alignment: .leading) {
                                Text(turn.prompt).lineLimit(1)
                                Text("\(chat.agent.name) · \(turn.model) · \(turn.status)")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(turn.date, style: .relative).font(.caption2)
                            }
                        }
                    }
                }
            }
            .overlay {
                if workspace.data.chats.allSatisfy({ $0.turns.isEmpty }) && (workspace.data.rooms ?? []).allSatisfy({ $0.messages.isEmpty }) {
                    ContentUnavailableView("No activity", systemImage: "clock")
                }
            }
            .navigationTitle("Activity")
        }
    }
}
