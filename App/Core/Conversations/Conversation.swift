import Foundation

struct Agent: Identifiable, Codable, Hashable {
    var id = UUID()
    var access: Access?
    var symbol: String?
    var accent: String?
    var name = "Tact"
    var instructions = "Answer directly. Distinguish facts from guesses. Never claim to have performed an action you cannot perform."
}

struct Turn: Identifiable, Codable {
    var id = UUID()
    let prompt: String
    let model: String
    var date = Date()
    var events: [String]?
    var copiedFrom: UUID?
    var reply = ""
    var status = "Running"
}

struct Conversation: Identifiable, Codable {
    var id = UUID()
    var bot: Bool?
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
