import Foundation

struct GroupDraft {
    var text = ""
    var targets: [UUID] = []
    var replyingTo: UUID?
    var rounds = 1
}

extension Workspace {
    var chat: Conversation? {
        guard let selected else { return nil }
        return data.chats.first { $0.id == selected && !$0.isBot }
    }

    var chatAgent: Agent {
        if let agent = chat?.agent { return effectiveAgent(agent) }
        return data.agents.first { $0.id == newAgentID } ?? data.agents.first { $0.id == data.defaultAgent } ?? data.agents[0]
    }

    // Unsent text stays in memory, keyed by thread or by agent for a new conversation.
    var draft: String {
        get { drafts[selected ?? chatAgent.id] ?? "" }
        set { drafts[selected ?? chatAgent.id] = newValue.isEmpty ? nil : newValue }
    }

    func start(_ agent: Agent) {
        guard data.identity(for: agent.id) == .agent(agent.id) else { return }
        selected = nil
        newAgentID = agent.id
        tab = .chat
    }

    func openChat(_ id: UUID) {
        guard data.chats.contains(where: { $0.id == id && !$0.isBot }) else { return }
        selected = id
        tab = .chat
    }

    func removeChat(_ id: UUID) {
        guard running != id, parallelReplies[id] == nil else { return }
        pauseQueue(id)
        let old = data
        data.savedPages?.removeAll { $0.chat == id }
        data.chats.removeAll { $0.id == id }
        guard save() else { data = old; return }
        if let removed = old.chats.first(where: { $0.id == id }) { removeGuestState(removed) }
        for page in Array(pages.values) where page.conversation == id { closePage(page) }
        images[id] = nil
        drafts[id] = nil
        if selected == id { selected = nil }
        cleanImages()
    }

    func clearHistory() {
        guard running == nil, parallelReplies.isEmpty else { return }
        let previous = data
        data.savedPages = nil
        data.chats.removeAll()
        for index in (data.rooms ?? []).indices {
            data.rooms?[index].space = nil
            data.rooms?[index].messages.removeAll()
            data.rooms?[index].deliveries = nil
        }
        guard save() else { data = previous; return }
        for removed in previous.chats { removeGuestState(removed) }
        for page in Array(pages.values) { closePage(page) }
        selected = nil
        images.removeAll()
        drafts.removeAll()
        groupDrafts.removeAll()
        queueAccess.removeAll()
        cleanImages()
    }

    func branch(_ turn: Turn, retry: Bool) {
        guard let branch = chat?.branch(before: turn.id), let items = loadImages(turn) else { return }
        data.chats.insert(branch, at: 0)
        selected = branch.id
        if !items.isEmpty { images[branch.id] = items }
        draft = turn.prompt
        if retry { send() }
    }
}
