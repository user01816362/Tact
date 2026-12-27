import Foundation

extension Workspace {
    struct Outgoing {
        let conversation: UUID
        let turn: UUID
        let text: String
    }

    func botReply(_ prompt: String, agent: Agent, route: BotRoute, update: Int, messageID: Int) async throws -> Outgoing? {
        try Task.checkCancellation()
        let provider = data.provider(for: agent.id)
        guard running == nil, route.endpoint == provider.endpoint,
              data.participants.contains(where: { $0.id == agent.id }), data.bot(agent.id)?.paused != true,
              let token = try? provider.key(), !token.isEmpty else {
            throw Provider.Failure.configuration
        }
        let conversation = data.chats.first { $0.bot == true && $0.agent.id == agent.id && $0.route == route }
            ?? Conversation(bot: true, route: route, agent: agent)
        guard !data.chats.contains(where: { chat in
            chat.route?.account == route.account && chat.turns.contains { $0.incomingID == update }
        }) else { return nil }
        run(prompt, in: conversation, provider: provider, incomingID: update, sourceMessageID: messageID)
        let target = conversation.id
        let job = task
        await withTaskCancellationHandler {
            await job?.value
        } onCancel: {
            job?.cancel()
            Task { @MainActor in
                if self.running == target && self.task == job { self.stop() }
            }
        }
        guard let result = data.chats.first(where: { $0.id == target })?.turns.last,
              result.incomingID == update, result.status == "Completed" else {
            throw Provider.Failure.incomplete
        }
        return Outgoing(conversation: target, turn: result.id, text: result.reply)
    }

    func recordReceipt(_ message: Outgoing, message id: Int) throws {
        guard let i = data.chats.firstIndex(where: { $0.id == message.conversation }),
              let j = data.chats[i].turns.firstIndex(where: { $0.id == message.turn }) else { throw CancellationError() }
        let previous = data.chats[i].turns[j].receiptIDs ?? []
        data.chats[i].turns[j].receiptIDs = previous + [id]
        // The delivery loop persists this ID together with the confirmed part count.
    }

    func markDelivery(_ message: Outgoing, status: String) throws {
        guard let i = data.chats.firstIndex(where: { $0.id == message.conversation }),
              let j = data.chats[i].turns.firstIndex(where: { $0.id == message.turn }) else { throw CancellationError() }
        data.chats[i].turns[j].delivery = status
        guard save() else { throw Provider.Failure.storage }
    }
}
