import Foundation

extension Workspace {
    func canSteer(_ id: UUID) -> Bool {
        guard running == id, compacting == nil, !editingQueues.contains(id),
              let chat = data.chats.first(where: { $0.id == id && !$0.isChannel }),
              let turn = chat.turns.last, turn.status == "Running",
              turn.recovery?.chatOnly != true, (turn.guidance?.count ?? 0) < 8,
              chat.followUps?.isEmpty != false else { return false }
        return !sessionAgent(chat.agent, in: chat).permittedTools.isEmpty
    }

    // Delivery and its recovery checkpoint commit together, before the next model request.
    func applySteering(_ state: inout RunRecovery, chat id: UUID, recoverable: Bool) throws {
        guard running == id, let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last, let item = data.chats[i].followUps?.first,
              item.steerTurn == data.chats[i].turns[j].id, let access = queueAccess[item.id],
              let last = state.exchanges.indices.last, state.exchanges[last].guidance == nil else { return }
        let chat = data.chats[i]
        guard access.provider == data.provider(for: chat.agent.id), access.agent == effectiveAgent(chat.agent),
              access.ssh == ssh[chat.agent.id]?.id, access.repository == repositories[chat.agent.id]?.id
        else { pauseQueue(id); throw Provider.Failure.changed }
        state.exchanges[last].guidance = item.text
        let prior = chat.turns[j].guidance ?? []
        data.chats[i].turns[j].guidance = prior + [item.text]
        data.chats[i].followUps?.removeFirst()
        data.chats[i].turns[j].recovery = recoverable ? state : nil
        guard save() else { data.chats[i] = chat; throw Provider.Failure.storage }
        queueAccess[item.id] = nil
    }
}
