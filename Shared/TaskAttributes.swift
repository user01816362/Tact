import ActivityKit
import Foundation

struct TaskAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var reviewing: Bool
        var result: String?
    }
    let turn: UUID
    let started: Date
}
