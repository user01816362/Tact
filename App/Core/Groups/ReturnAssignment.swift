import Foundation

extension Workspace {
    // The group composer is the final review. Never send a private response automatically.
    func returnAssignment(_ conversation: UUID, turn: UUID) {
        guard let chat = data.chats.first(where: { $0.id == conversation && !$0.isChannel }),
              let bot = chat.botID, let origin = chat.assignment,
              let room = data.rooms?.first(where: { $0.id == origin.room }),
              room.members.contains(bot), data.bot(bot)?.paused == false,
              room.messages.contains(where: { $0.id == origin.message }),
              let latest = chat.turns.last, latest.id == turn, latest.status == "Completed",
              !latest.reply.isEmpty else { return }
        var draft = groupDrafts[room.id] ?? GroupDraft()
        guard draft.text.isEmpty, draft.replyingTo == nil else {
            issue = String(localized: "The group has an unfinished draft. Finish it before returning this reply.")
            return
        }
        draft.replyingTo = origin.message
        draft.text = String(localized: "From \(chat.agent.name)") + "\n" + latest.reply
        groupDrafts[room.id] = draft
        botPath = [.group(room.id, focus: origin.message)]
    }
}
