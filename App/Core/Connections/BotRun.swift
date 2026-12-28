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
        guard run(prompt, in: conversation, provider: provider, incomingID: update, sourceMessageID: messageID) else {
            throw Provider.Failure.storage
        }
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

    private func updateTurn(_ message: Outgoing, apply: (inout Turn) -> Void) throws {
        guard let i = data.chats.firstIndex(where: { $0.id == message.conversation }),
              let j = data.chats[i].turns.firstIndex(where: { $0.id == message.turn }) else { throw CancellationError() }
        apply(&data.chats[i].turns[j])
    }

    func recordReceipt(_ message: Outgoing, message id: Int) throws {
        // The delivery loop persists this ID together with the confirmed part count.
        try updateTurn(message) { $0.receiptIDs = ($0.receiptIDs ?? []) + [id] }
    }

    func markDelivery(_ message: Outgoing, status: String) throws {
        try updateTurn(message) { $0.delivery = status }
        guard save() else { throw Provider.Failure.storage }
    }

    func performChannelAction(_ action: TelegramAPI.Action, chat: UUID, route: BotRoute,
                              turn: UUID, replacement: String) async throws {
        guard let current = data.chats.first(where: { $0.id == chat && $0.route == route }),
              let original = current.turns.first(where: { $0.id == turn && $0.status == "Completed" }),
              let api = channels[current.agent.id]?.authorized(for: route) else { throw CancellationError() }
        try await api.perform(action, route: route, turn: original, replacement: replacement)
        guard action == .edit || action == .delete else { return }
        guard let i = data.chats.firstIndex(where: { $0.id == chat && $0.route == route }),
              let j = data.chats[i].turns.firstIndex(where: { $0.id == turn }) else { throw Provider.Failure.storage }
        if action == .edit { data.chats[i].turns[j].editedDelivery = replacement }
        if action == .delete { data.chats[i].turns[j].delivery = "Removed from channel" }
        guard save() else { throw Provider.Failure.storage }
    }
}
