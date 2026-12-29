import Foundation

enum BotDestination: Hashable {
    case chat(UUID, session: UUID?, focus: UUID? = nil)
    case group(UUID, focus: UUID? = nil)
}


struct BotInbox {
    enum Item: Identifiable {
        case direct(ChatBot, Conversation?)
        case group(BotRoom)

        var id: UUID {
            switch self {
            case .direct(let bot, _): bot.id
            case .group(let room): room.id
            }
        }

        var name: String {
            switch self {
            case .direct(let bot, _): bot.identity.name
            case .group(let room): room.name
            }
        }

        var pinned: Bool {
            switch self {
            case .direct(let bot, _): bot.pinned
            case .group(let room): room.pinned == true
            }
        }

        var latest: Date? {
            switch self {
            case .direct(_, let chat): chat?.turns.last?.date
            case .group(let room): [room.messages.last?.date, room.deliveries?.last?.date].compactMap { $0 }.max()
            }
        }
    }

    struct Hit: Identifiable {
        let id: UUID
        let name: String
        let preview: String
        let date: Date
        let destination: BotDestination
    }

    let entries: [Item]
    let hits: [Hit]

    init(bots: [ChatBot], rooms: [BotRoom], chats: [Conversation], query: String) {
        let identities = Dictionary(bots.map { ($0.id, $0.identity.name) }, uniquingKeysWith: { first, _ in first })
        var newest = [UUID: Conversation]()
        var matches = [Hit]()
        func excerpt(_ content: String) -> String? {
            guard let range = content.localizedStandardRange(of: query) else { return nil }
            let prefix = content[..<range.lowerBound].suffix(24)
            return (prefix.startIndex == content.startIndex ? "" : "…") + String(prefix) + String(content[range.lowerBound...].prefix(110))
        }

        for chat in chats where !chat.isChannel {
            guard let id = chat.botID, chat.agent.id == id, let name = identities[id] else { continue }
            if newest[id] == nil { newest[id] = chat }
            guard !query.isEmpty else { continue }
            for turn in chat.turns where turn.copiedFrom == nil {
                guard let preview = excerpt(turn.prompt) ?? excerpt(turn.reply) else { continue }
                matches.append(Hit(id: turn.id, name: name, preview: preview, date: turn.date,
                                   destination: .chat(id, session: chat.id, focus: turn.id)))
            }
        }
        if !query.isEmpty {
            for room in rooms {
                for message in room.messages {
                    guard let text = excerpt(message.body) else { continue }
                    matches.append(Hit(id: message.id, name: room.name, preview: "\(message.displaySpeaker) · \(text)",
                                       date: message.date, destination: .group(room.id, focus: message.id)))
                }
            }
        }
        let items = bots.map { Item.direct($0, newest[$0.id]) } + rooms.map(Item.group)
        entries = items.filter { query.isEmpty || $0.name.localizedStandardContains(query) }.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            if $0.latest != $1.latest { return ($0.latest ?? .distantPast) > ($1.latest ?? .distantPast) }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        hits = matches.sorted { $0.date > $1.date }
    }
}
