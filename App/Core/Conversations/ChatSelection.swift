import Foundation

struct GroupDraft {
    var text = ""
    var target: UUID?
    var replyingTo: UUID?
    var rounds = 1
}

extension Workspace {
    var chat: Conversation? {
        guard let selected else { return nil }
        return data.chats.first { $0.id == selected && $0.bot != true }
    }

    var chatAgent: Agent {
        if let agent = chat?.agent { return effectiveAgent(agent) }
        return data.agents.first { $0.id == newAgentID } ?? data.agents[0]
    }

    // Unsent text stays in memory, keyed by thread or by agent for a new conversation.
    var draft: String {
        get { drafts[selected ?? chatAgent.id] ?? "" }
        set { drafts[selected ?? chatAgent.id] = newValue.isEmpty ? nil : newValue }
    }

    func start(_ agent: Agent) {
        selected = nil
        newAgentID = agent.id
        tab = .chat
    }

    func openChat(_ id: UUID) {
        guard data.chats.contains(where: { $0.id == id && $0.bot != true }) else { return }
        selected = id
        tab = .chat
    }

    func removeChat(_ id: UUID) {
        guard running != id else { return }
        data.chats.removeAll { $0.id == id }
        drafts[id] = nil
        if selected == id { selected = nil }
        save()
    }

    func clearHistory() {
        guard running == nil else { return }
        data.chats.removeAll()
        for index in (data.rooms ?? []).indices {
            data.rooms?[index].messages.removeAll()
        }
        selected = nil
        drafts.removeAll()
        groupDrafts.removeAll()
        save()
        publishSnapshot()
    }

    func branch(_ turn: Turn, retry: Bool) {
        guard let chat, let index = chat.turns.firstIndex(where: { $0.id == turn.id }) else { return }
        var branch = Conversation(agent: chat.agent)
        branch.turns = chat.turns.prefix(index).map { original in
            var copy = original
            copy.recovery = nil
            copy.copiedFrom = original.copiedFrom ?? original.id
            copy.id = UUID()
            return copy
        }
        data.chats.insert(branch, at: 0)
        selected = branch.id
        draft = turn.prompt
        if retry { send() }
    }
}
