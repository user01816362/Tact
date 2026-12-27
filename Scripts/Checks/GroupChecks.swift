import Foundation

enum GroupChecks {
    static func verify(_ original: Agent, bot: ChatBot, local: Conversation, channel: Conversation) throws {
        let other = Agent(name: "Research Desk")
        let members = [original, other]
        let selected = try GroupRecipients.resolve("@Research Desk, @Research @Research check", selected: [], members: members)
        precondition(selected.map(\.id) == [other.id, original.id])
        do {
            _ = try GroupRecipients.resolve("@Researcher hi", selected: [], members: members)
            fatalError("Sent unknown mention to everyone")
        } catch GroupRecipients.Issue.unavailable {}
        do {
            _ = try GroupRecipients.resolve("@Research hi", selected: [], members: members + [bot.identity])
            fatalError("Routed an ambiguous mention")
        } catch GroupRecipients.Issue.ambiguous {}
        do {
            _ = try GroupRecipients.resolve("@Research Desk: check", selected: [], members: members, paused: [other.id])
            fatalError("Paused name was routed to the shorter name")
        } catch GroupRecipients.Issue.unavailable {}
        do {
            _ = try GroupRecipients.resolve("@Research check", selected: [], members: members + [bot.identity], paused: [bot.id])
            fatalError("Paused duplicate hid an ambiguous mention")
        } catch GroupRecipients.Issue.ambiguous {}
        do {
            _ = try GroupRecipients.resolve("@Research", selected: [], members: members)
            fatalError("Sent a mention without a question")
        } catch GroupRecipients.Issue.empty {}
        do {
            _ = try GroupRecipients.resolve("@Research check", selected: [other.id], members: members)
            fatalError("Contradictory routing was accepted")
        } catch GroupRecipients.Issue.conflict {}
        let order = [other.id, original.id]
        let chosen = try GroupRecipients.resolve("check", selected: order, members: members)
        let everyone = try GroupRecipients.resolve("check", selected: [], members: members, paused: [other.id])
        precondition(chosen.map(\.id) == order && everyone.map(\.id) == [original.id])
        precondition(GroupRecipients.rounds(9, count: 2) == 3 && GroupRecipients.rounds(3, count: 1) == 1)
        let task = UUID()
        let ask = RoomMessage(task: task, author: nil, speaker: "You", parent: nil, retryOf: nil, body: "Question")
        let first = RoomMessage(task: task, author: other.id, speaker: other.name,
                                parent: ask.id, retryOf: nil, body: "Draft")
        let retry = RoomMessage(task: UUID(), author: other.id, speaker: other.name,
                                parent: ask.id, retryOf: first.id, body: "Final")
        let room = BotRoom(name: "Group", members: order, messages: [ask, first, retry], pinned: true)
        let branch = RoomMessage.branch(endingAt: retry.id, in: room.messages)
        precondition(branch.map(\.id) == [retry.id, ask.id])
        let newer = Conversation(bot: true, botID: bot.id, agent: bot.identity)
        let inbox = BotInbox(bots: [bot], rooms: [room], chats: [newer, local, channel], query: "question")
        precondition(inbox.hits.count == 2)
        precondition(inbox.hits.contains { $0.destination == .chat(bot.id, session: local.id, focus: local.turns[0].id) })
        precondition(inbox.hits.contains { $0.destination == .group(room.id, focus: ask.id) })
        let all = BotInbox(bots: [bot], rooms: [room], chats: [local], query: "")
        precondition(all.entries.first?.id == room.id && all.hits.isEmpty)
        print("Group addressing, ordering, branch context and private inbox search passed")
    }
}
