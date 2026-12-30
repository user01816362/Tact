import Foundation

struct RunSummary: Codable {
    let chats: Int
    let groups: Int
    let active: Bool
    let waiting: Bool
    let updated: Date
    var tasks: Int?
    var approvals: Int?
    var queued: Int?
    var scheduled: Int?
    var inbox: Int?
    var terminals: Int?

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.user01816362.Tact")?
            .appending(path: "Summary.json")
    }
}
