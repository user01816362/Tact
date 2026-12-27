import Foundation

struct Archive: Codable {
    var agents = [Agent()]
    var bots: [ChatBot]?
    var chats: [Conversation] = []
    var provider = Provider()
    var notifications: Bool?
    var clearCache: Bool?
    var rooms: [BotRoom]?
    var sources: [ImageSource]?
    var registrySources: [RegistryImageSource]? = nil
}

extension Archive {
    var participants: [Agent] { agents + (bots ?? []).map(\.identity) }

    func bot(_ id: UUID) -> ChatBot? { bots?.first { $0.id == id } }

    func sessions(for id: UUID) -> [Conversation] {
        chats.filter { $0.botID == id && $0.agent.id == id && !$0.isChannel }
    }

    func members(of room: BotRoom) -> [Agent] {
        let all = participants
        return room.members.compactMap { id in all.first { $0.id == id } }
    }

    func groupSpeakers(_ room: BotRoom, text: String, targets: [UUID]) throws -> [Agent] {
        let paused = Set((bots ?? []).filter(\.paused).map(\.id))
        return try GroupRecipients.resolve(text, selected: targets, members: members(of: room), paused: paused)
    }

    func provider(for id: UUID) -> Provider {
        var selected = provider
        if let bot = bot(id), let model = bot.model, bot.modelEndpoint == provider.endpoint {
            selected.model = model
        }
        return selected
    }
}
