import SwiftUI

struct GroupComposer: View {
    @Environment(Workspace.self) private var workspace
    let room: BotRoom
    @Binding var draft: GroupDraft

    private var members: [Agent] {
        room.members.compactMap { id in
            workspace.data.participants.first { $0.id == id && workspace.data.bot(id)?.paused != true }
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            if let id = draft.replyingTo, let message = room.messages.first(where: { $0.id == id }) {
                HStack {
                    Label("Replying to \(message.speaker) · \(message.body)", systemImage: "arrowshape.turn.up.left")
                        .lineLimit(2)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel reply", systemImage: "xmark") { draft.replyingTo = nil }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            let target = members.first { $0.id == draft.target }
            if let target {
                Text("To \(target.name)").font(.caption).foregroundStyle(.secondary)
            } else if draft.rounds > 1 {
                Text("\(draft.rounds) rounds").font(.caption).foregroundStyle(.secondary)
            }
            MessageBar(prompt: "Message or @mention", text: $draft.text, conversationID: room.id, send: send) {
                Menu {
                    Picker("Recipient", selection: $draft.target) {
                        Text("Everyone").tag(nil as UUID?)
                        ForEach(members) { member in
                            Text(member.name).tag(Optional(member.id))
                        }
                    }
                    if draft.target == nil {
                        Picker("Rounds", selection: $draft.rounds) {
                            Text("1 round").tag(1)
                            Text("2 rounds").tag(2)
                            Text("3 rounds").tag(3)
                        }
                    }
                } label: {
                    Label(target?.name ?? "Everyone", systemImage: target == nil ? "person.3" : "person")
                }
                .menuStyle(.button)
                .accessibilityHint("Choose who replies and how many times")
            }
        }
        .tactContentWidth(880)
    }

    private func send() {
        guard workspace.running == nil else { return }
        workspace.discuss(
            roomID: room.id,
            text: draft.text,
            target: draft.target,
            replyingTo: draft.replyingTo ?? room.messages.last?.id,
            retry: nil,
            rounds: draft.rounds
        )
        if workspace.running == room.id {
            draft.text = ""
            draft.replyingTo = nil
        }
    }
}
