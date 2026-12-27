import Foundation

struct Turn: Identifiable, Codable {
    var id = UUID()
    let prompt: String
    let model: String
    var date = Date()
    var events: [String]?
    var steps: [ToolStep]?
    var copiedFrom: UUID?
    var reply = ""
    var status = "Running"
}
