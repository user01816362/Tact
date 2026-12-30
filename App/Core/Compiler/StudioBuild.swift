import Foundation

struct StudioBuild: Identifiable, Codable {
    var id = UUID()
    var started = Date()
    let app: Bool
    let sdk: String
    var finished: Date?
    var failure: String?
}
