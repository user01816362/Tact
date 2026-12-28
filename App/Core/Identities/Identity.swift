import Foundation

enum Identity: Hashable, Identifiable {
    case agent(UUID)
    case bot(UUID)

    var id: UUID {
        switch self {
        case .agent(let id), .bot(let id): id
        }
    }

    var isBot: Bool {
        if case .bot = self { return true }
        return false
    }

    func resolve(in archive: Archive) -> Agent? {
        switch self {
        case .agent(let id): archive.agents.first { $0.id == id }
        case .bot(let id): archive.bot(id)?.identity
        }
    }

    func owns(_ chat: Conversation) -> Bool {
        guard chat.agent.id == id, !chat.isChannel else { return false }
        return isBot ? chat.botID == id : !chat.isBot
    }
}

extension Archive {
    var botIdentities: [Agent] { (bots ?? []).map(\.identity) }

    func identity(for id: UUID) -> Identity? {
        let agent = agents.contains { $0.id == id }
        let bot = self.bot(id) != nil
        guard agent != bot else { return nil }
        return agent ? .agent(id) : .bot(id)
    }

    // Malformed imports must not let a bot inherit an agent's keys, permissions or drafts.
    func validateIdentities() throws {
        let owners = participants.map(\.id)
        let ids = owners + chats.map(\.id) + (rooms ?? []).map(\.id)
        guard Set(ids).count == ids.count else { throw Provider.Failure.storage }
        let agents = Set(self.agents.map(\.id))
        let bots = Set(botIdentities.map(\.id))
        for chat in chats where !chat.isChannel {
            if let botID = chat.botID {
                guard chat.agent.id == botID, !agents.contains(botID) else { throw Provider.Failure.storage }
            } else if bots.contains(chat.agent.id) { throw Provider.Failure.storage }
        }
    }
}
