import Foundation

struct BotRoute: Codable, Equatable, Sendable {
    let account: String
    let sender: Int64
    let chat: Int64
    let endpoint: String
    var topic: Int?
}
