import Foundation

struct BotRoom: Identifiable, Codable {
    var id = UUID()
    var name: String
    var members: [UUID]
    var messages: [RoomMessage] = []
    var pinned: Bool?
    var leader: UUID?
    var space: SharedSpace?
    var deliveries: [GroupDelivery]?
}

struct RoomMessage: Identifiable, Codable {
    var id = UUID()
    let task: UUID
    let author: UUID?
    let speaker: String
    let parent: UUID?
    let retryOf: UUID?
    var date = Date()
    var body: String
    var state = "Completed"
    var model: String?
    var endpoint: String?
    var failure: String?
    var recipients: [UUID]?
    var recipientNames: [String]?
    var quoted: Bool?
    var usage: TokenUsage?
    var spaceRevision: UUID?
    var delivery: UUID?
    var stage: TeamStage?
    var groupActions: [String]?
    var acceptedDraft: UUID?
}

extension RoomMessage {
    var displaySpeaker: String {
        author == nil && delivery == nil ? NSLocalizedString("You", comment: "Author of an outgoing group message") : speaker
    }

    static func branch(endingAt id: UUID?, in transcript: [RoomMessage]) -> [RoomMessage] {
        let lookup = Dictionary(transcript.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var branch: [RoomMessage] = []
        var visited = Set<UUID>()
        var cursor = id
        while let current = cursor, visited.insert(current).inserted,
              let message = lookup[current], branch.count < 24 {
            if message.state == "Completed" { branch.append(message) }
            cursor = message.parent
        }
        return branch
    }
}
