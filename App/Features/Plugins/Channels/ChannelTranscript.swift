import SwiftUI

struct ChannelTranscript: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID

    var body: some View {
        if let chat = workspace.data.chats.first(where: { $0.id == id && $0.isChannel }) {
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
                            TurnResponse(turn: turn, storeID: chat.agent.id)
                            if let edit = turn.editedDelivery {
                                Text("Edited reply").font(.caption)
                                Text(verbatim: edit).textSelection(.enabled)
                            }
                            ChannelMessageActions(chat: chat, turn: turn)
                            if let delivery = turn.delivery {
                                Label(DisplayText.label(delivery), systemImage: turn.deliveryConfirmed ? "checkmark" : "exclamationmark.circle")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding()
                .tactContentWidth(880)
            }
            .transcriptScroll()
            .navigationTitle("Channel conversation")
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
