import Foundation

struct ScheduledPrompt: Identifiable, Codable {
    var id = UUID()
    let owner: UUID
    let bot: Bool
    let instructions: String
    let endpoint: String
    let model: String
    let prompt: String
    let date: Date
    var blocked = false

    func eligible(at now: Date) -> Bool {
        !blocked && date <= now && now.timeIntervalSince(date) < 300
    }
}
