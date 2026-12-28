import Foundation

// A bot owns a fresh identity and workspace even when its instructions came from an agent.
struct ChatBot: Codable, Identifiable, Hashable {
    var identity = Agent(access: .ask, symbol: "text.bubble.fill", name: "")
    var pinned = false
    var paused = false
    var model: String?
    var modelEndpoint: String?
    var id: UUID { identity.id }

    mutating func copyInstructions(from source: Agent) {
        identity.name = source.name
        identity.role = source.role
        identity.symbol = source.symbol
        identity.accent = source.accent
        identity.instructions = source.instructions
    }
}
