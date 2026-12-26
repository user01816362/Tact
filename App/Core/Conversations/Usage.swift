import Foundation

struct Usage {
    struct Counts {
        var direct = 0
        var bot = 0
        var group = 0
    }

    private(set) var totals = Counts()
    private(set) var agents: [UUID: Counts] = [:]

    init(_ archive: Archive) {
        for chat in archive.chats {
            let requests = chat.turns.count { $0.copiedFrom == nil }
            if chat.bot == true {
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
                    agents[author, default: Counts()].group += 1
                }
            }
        }
    }
}
