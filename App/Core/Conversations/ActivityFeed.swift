import Foundation

struct ActivityItem: Identifiable {
    enum Kind: String, CaseIterable {
        case agent = "Agents"
        case bot = "Bots"
        case group = "Groups"
    }

    let id: UUID
    let conversationID: UUID
    let kind: Kind
    let title: String
    let detail: String
    let date: Date
    let status: String
    let isCurrent: Bool
}

extension Archive {
    func activity(running: UUID?, waiting: Bool,
                  scope: WorkScope? = nil) -> [ActivityItem] {
        var items: [ActivityItem] = []
        for chat in chats {
            if let scope, !scope.includes(chat.id) { continue }
            let turns = scope?.latestOnly(chat.id) == true ? chat.turns.suffix(1) : chat.turns[...]
            for turn in turns where turn.copiedFrom == nil {
                if let scope, !scope.includes(chat.id, task: turn.id, latest: chat.turns.last?.id) { continue }
                let current = chat.id == running && turn.id == chat.turns.last?.id
                items.append(ActivityItem(
                    id: turn.id, conversationID: chat.id,
                    kind: bot(chat.agent.id) == nil ? .agent : .bot,
                    title: turn.prompt.isEmpty ? String(localized: "Photos") : String(turn.prompt.prefix(200)), detail: chat.agent.name,
                    date: turn.date, status: current && waiting ? "Approval needed" : turn.activityStatus,
                    isCurrent: current
                ))
            }
        }
        for room in rooms ?? [] {
            // Each round and speaker belongs to the same submitted group task.
            if let scope, !scope.includes(room.id) { continue }
            let messages = scope?.latestOnly(room.id) == true ? room.messages.suffix(1) : room.messages[...]
            var seen: Set<UUID> = []
            for message in messages.reversed() {
                if let scope, !scope.includes(room.id, task: message.task, latest: room.messages.last?.task) { continue }
                guard seen.insert(message.task).inserted else { continue }
                let current = room.id == running && message.id == room.messages.last?.id
                items.append(ActivityItem(
                    id: message.task, conversationID: room.id, kind: .group, title: room.name,
                    detail: "\(message.speaker) · \(message.body.prefix(160))",
                    date: message.date, status: current ? "Running" : message.state, isCurrent: current
                ))
            }
        }
        return items.sorted { $0.date > $1.date }
    }
}
