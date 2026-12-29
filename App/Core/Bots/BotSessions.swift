import Foundation

extension Workspace {
    @discardableResult
    func saveBot(_ bot: ChatBot) -> Bool {
        guard !data.agents.contains(where: { $0.id == bot.id }) else { return false }
        let old = data.bots
        var updated = old ?? []
        if let index = updated.firstIndex(where: { $0.id == bot.id }) {
            updated[index] = bot
        } else {
            updated.append(bot)
        }
        data.bots = updated
        guard save() else { data.bots = old; return false }
        if bot.paused {
            channels[bot.id]?.stop()
            for chat in data.sessions(for: bot.id) { parallelReplies[chat.id]?.cancel() }
        }
        if bot.paused && (data.chats.contains { $0.id == running && $0.agent.id == bot.id }
            || activeSpeakers.contains(bot.id)) {
            stop()
        }
        return true
    }

    func sendToBot(_ id: UUID, session: UUID?) -> UUID? {
        let key = session ?? id
        let text = (drafts[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bot = data.bot(id), !bot.paused, running == nil,
              !text.isEmpty || images[key]?.isEmpty == false else { return nil }
        let provider = data.provider(for: id)
        guard !provider.model.isEmpty, let token = try? provider.key(), !token.isEmpty else {
            presentation = .providerSettings
            return nil
        }
        var conversation: Conversation
        if let session {
            guard let existing = data.sessions(for: id).first(where: { $0.id == session }) else { return nil }
            conversation = existing
        } else {
            conversation = Conversation(bot: true, botID: id, agent: bot.identity)
            if let origin = pendingAssignments[id] {
                guard let room = data.rooms?.first(where: { $0.id == origin.room }),
                      room.members.contains(id), room.messages.contains(where: { $0.id == origin.message }) else {
                    issue = String(localized: "This assignment is no longer available. Clear the draft to start again.")
                    return nil
                }
                conversation.assignment = origin
            }
        }
        guard run(text, in: conversation, provider: provider, images: images[key] ?? []) else { return nil }
        drafts[key] = nil
        images[key] = nil
        return conversation.id
    }

    func branchBot(_ id: UUID, session: UUID?, turn: Turn, retry: Bool) -> UUID? {
        guard let source = data.sessions(for: id).first(where: { $0.id == session }),
              let branch = source.branch(before: turn.id), let items = loadImages(turn) else { return nil }
        data.chats.insert(branch, at: 0)
        if !items.isEmpty { images[branch.id] = items }
        drafts[branch.id] = turn.prompt
        if retry { _ = sendToBot(id, session: branch.id) }
        return branch.id
    }
}
