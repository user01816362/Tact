import Foundation

struct Conversation: Identifiable, Codable {
    var id = UUID()
    var bot: Bool?
    var botID: UUID?
    var route: BotRoute?
    var agent: Agent
    var turns: [Turn] = []
    var title: String { turns.first.map { String($0.prompt.prefix(60)) } ?? "New chat" }
}

extension Conversation {
    // Earlier archives used bot=true exclusively for external messages.
    var isChannel: Bool { route != nil || (bot == true && botID == nil) }
    var isBot: Bool { botID != nil || isChannel }

    func branch(before id: UUID) -> Conversation? {
        guard !isChannel, let index = turns.firstIndex(where: { $0.id == id }) else { return nil }
        var branch = Conversation(bot: bot, botID: botID, agent: agent)
        branch.turns = turns.prefix(index).map { original in
            var copy = original
            copy.recovery = nil
            copy.copiedFrom = original.copiedFrom ?? original.id
            copy.id = UUID()
            return copy
        }
        return branch
    }

    var completedMessages: [[String: String]] {
        var result: [[String: String]] = []
        for prior in turns.dropLast() where prior.status == "Completed" {
            if isChannel && prior.delivery != "Sent" { continue }
            result.append(["role": "user", "content": prior.prompt])
            let answer = isChannel ? prior.editedDelivery ?? prior.reply : prior.reply
            result.append(["role": "assistant", "content": answer])
        }
        return result
    }
}
