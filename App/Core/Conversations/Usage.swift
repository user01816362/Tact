import Foundation

struct Usage {
    struct Counts {
        var direct = 0
        var bot = 0
        var group = 0
        var channel = 0
        var tokens: TokenUsage?

        mutating func add(_ value: TokenUsage?) {
            guard let value else { return }
            tokens = TokenUsage.sum([tokens, value].compactMap { $0 })
        }
    }

    private(set) var totals = Counts()
    private(set) var agents: [UUID: Counts] = [:]

    init(_ archive: Archive) {
        for chat in archive.chats {
            let requests = chat.turns.count { $0.copiedFrom == nil }
            let usage = chat.reportedUsage
            totals.add(usage)
            agents[chat.agent.id, default: Counts()].add(usage)
            if chat.isChannel {
                totals.channel += requests
                agents[chat.agent.id, default: Counts()].channel += requests
            } else if chat.isBot {
                totals.bot += requests
                agents[chat.agent.id, default: Counts()].bot += requests
            } else {
                totals.direct += requests
                agents[chat.agent.id, default: Counts()].direct += requests
            }
        }
        for room in archive.rooms ?? [] {
            for message in room.messages {
                if let author = message.author {
                    totals.group += 1
                    totals.add(message.usage)
                    agents[author, default: Counts()].add(message.usage)
                    agents[author, default: Counts()].group += 1
                }
            }
        }
    }
}
