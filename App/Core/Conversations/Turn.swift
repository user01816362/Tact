import Foundation

struct Turn: Identifiable, Codable {
    var id = UUID()
    let prompt: String
    let model: String
    var date = Date()
    var events: [String]?
    var steps: [ToolStep]?
    var copiedFrom: UUID?
    var recovery: RunRecovery?
    var failure: String?
    var incomingID: Int?
    var delivery: String?
    var sourceMessageID: Int?
    var editedDelivery: String?
    var receiptIDs: [Int]?
    var reply = ""
    var status = "Running"
    var endpoint: String?
    var effort: String?
    var contextLimit: Int?
    var reports: [TokenUsage]?
    var requests: Int?
    var lastRequest: TokenUsage?
    var imageIDs: [UUID]?
    var guidance: [String]?
    var skillVersion: UUID?
    var duration: TimeInterval?

    var usage: TokenUsage? { TokenUsage.sum(reports ?? []) }
}

extension Turn {
    var deliveryConfirmed: Bool { delivery == BotDelivery.sent }
    var activityStatus: String {
        if steps?.contains(where: \.unconfirmed) == true { return "Outcome unconfirmed" }
        if steps?.contains(where: \.expiredApproval) == true { return "Approval expired" }
        return status == "Completed" ? (delivery ?? status) : status
    }
}
