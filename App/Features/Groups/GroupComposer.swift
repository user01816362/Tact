import SwiftUI

struct GroupComposer: View {
    @Environment(Workspace.self) private var workspace
    let room: BotRoom
    @Binding var draft: GroupDraft

    private var members: [Agent] {
        room.members.compactMap { id in workspace.data.agents.first { $0.id == id } }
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
            MessageField(prompt: "Message the group", text: $draft.text)
            HStack(spacing: 10) {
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
                    if let member = members.first(where: { $0.id == draft.target }) {
                        Label("To \(member.name)", systemImage: "person")
                    } else if draft.rounds == 1 {
                        Label("Everyone · 1 round", systemImage: "person.3")
                    } else {
                        Label("Everyone · \(draft.rounds) rounds", systemImage: "person.3")
                    }
                }
                .font(.subheadline)
                .frame(minHeight: 44)
                .accessibilityHint("Choose who replies and how many times")
                Spacer(minLength: 0)
                RunAction(
                    conversationID: room.id,
                    canSend: !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    send: send
                )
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
