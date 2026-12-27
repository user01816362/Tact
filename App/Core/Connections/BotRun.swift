import Foundation

extension Workspace {
    struct Outgoing {
        let conversation: UUID
        let turn: UUID
        let text: String
    }

    func botReply(_ prompt: String, agent: Agent, route: BotRoute, update: Int) async throws -> Outgoing? {
        try Task.checkCancellation()
        guard running == nil, route.endpoint == data.provider.endpoint,
              let token = try? data.provider.key(), !token.isEmpty else {
            throw Provider.Failure.configuration
        }
        let conversation = data.chats.first { $0.bot == true && $0.agent.id == agent.id && $0.route == route }
            ?? Conversation(bot: true, route: route, agent: agent)
        guard !conversation.turns.contains(where: { $0.incomingID == update }) else { return nil }
        run(prompt, in: conversation, provider: data.provider, incomingID: update)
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
        let message = Outgoing(conversation: target, turn: result.id, text: String(result.reply.prefix(4000)))
        markDelivery(message, status: "Delivery unconfirmed")
        return message
    }

    func markDelivery(_ message: Outgoing, status: String) {
        guard let i = data.chats.firstIndex(where: { $0.id == message.conversation }),
              let j = data.chats[i].turns.firstIndex(where: { $0.id == message.turn }) else { return }
        data.chats[i].turns[j].delivery = status
        save()
    }
}
