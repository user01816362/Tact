import Foundation

struct Conversation: Identifiable, Codable {
    var id = UUID()
    var bot: Bool?
    var route: BotRoute?
    var agent: Agent
    var turns: [Turn] = []
    var title: String { turns.first.map { String($0.prompt.prefix(60)) } ?? "New chat" }
}

struct Archive: Codable {
    var agents = [Agent()]
    var chats: [Conversation] = []
    var provider = Provider()
    var notifications: Bool?
    var clearCache: Bool?
    var rooms: [BotRoom]?
    var sources: [ImageSource]?
    var registrySources: [RegistryImageSource]? = nil
}
