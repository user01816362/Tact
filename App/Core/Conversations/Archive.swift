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

    func provider(for id: UUID) -> Provider {
        var selected = provider
        if let bot = bot(id), let model = bot.model, bot.modelEndpoint == provider.endpoint {
            selected.model = model
        }
        return selected
    }
}
