import Foundation

struct ReplyUsage {
    struct Route: Hashable {
        let endpoint: String?
        let model: String?
    }

    struct Counts {
        var replies = 0
        var missing = 0
        var tokens = 0
    }

    private(set) var routes: [Route: Counts] = [:]
    private(set) var daily: [Date: Counts] = [:]

    init(_ archive: Archive, owner: UUID?, since: Date?, calendar: Calendar = .current) {
        func record(_ date: Date, _ endpoint: String?, _ model: String?, _ usage: TokenUsage?) {
            guard since.map({ date >= $0 }) ?? true else { return }
            let day = calendar.startOfDay(for: date)
            let route = Route(endpoint: endpoint, model: model)
            routes[route, default: Counts()].add(usage)
            daily[day, default: Counts()].add(usage)
        }
        for chat in archive.chats where owner == nil || chat.agent.id == owner {
            for turn in chat.turns where turn.copiedFrom == nil && turn.status == "Completed" {
                record(turn.date, turn.endpoint, turn.model, turn.usage)
            }
        }
        for room in archive.rooms ?? [] {
            for message in room.messages where message.author != nil && (owner == nil || message.author == owner) && message.state == "Completed" {
                record(message.date, message.endpoint, message.model, message.usage)
            }
        }
    }
}

private extension ReplyUsage.Counts {
    mutating func add(_ usage: TokenUsage?) {
        replies += 1
        if let usage { tokens += usage.total } else { missing += 1 }
    }
}
