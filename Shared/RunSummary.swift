import Foundation

struct RunSummary: Codable {
    let chats: Int
    let groups: Int
    let active: Bool
    let waiting: Bool
    let updated: Date
    var allProfiles: Bool?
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

struct ActivityCounts: Equatable {
    let chats: Int
    let groups: Int
    let running: Int
    let approvals: Int
    let queued: Int
    let scheduled: Int
    let inbox: Int
    let terminals: Int
    var allProfiles = false
    static let scopeKey = "widgetIncludesAllProfiles"

    static func combined(_ values: [Self]) -> Self {
        func sum(_ key: KeyPath<Self, Int>) -> Int { values.reduce(0) { $0 + $1[keyPath: key] } }
        return Self(chats: sum(\.chats), groups: sum(\.groups), running: sum(\.running),
                    approvals: sum(\.approvals), queued: sum(\.queued), scheduled: sum(\.scheduled),
                    inbox: sum(\.inbox), terminals: sum(\.terminals), allProfiles: true)
    }

    func summary(at date: Date) -> RunSummary {
        RunSummary(chats: chats, groups: groups, active: running > 0, waiting: approvals > 0,
                   updated: date, allProfiles: allProfiles, tasks: running, approvals: approvals,
                   queued: queued, scheduled: scheduled, inbox: inbox, terminals: terminals)
    }
}
