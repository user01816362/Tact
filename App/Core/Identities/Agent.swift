import Foundation

enum Access: String, Codable, CaseIterable {
    case off = "Chat only"
    case plan = "Plan · read only"
    case ask = "Ask each time"
    case automatic = "YOLO · tools"
}

struct Agent: Identifiable, Codable, Hashable {
    var id = UUID()
    var access: Access?
    var pluginServers: [PluginServer]?
    var browserOrigin: String?
    var extraGrants: Set<String>?
    var reviewTools: Set<String>?
    var disabledTools: Set<String>?
    var symbol: String?
    var accent: String?
    var role: String?
    var name = "Tact"
    var instructions = "Answer directly. Distinguish facts from guesses. Never claim to have performed an action you cannot perform."
}
