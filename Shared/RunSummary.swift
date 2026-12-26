import Foundation

struct RunSummary: Codable {
    let chats: Int
    let groups: Int
    let active: Bool
    let waiting: Bool
    let updated: Date

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.user01816362.Tact")?
            .appending(path: "Summary.json")
    }
}
