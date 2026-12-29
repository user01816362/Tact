import Foundation

enum BotChecks {
    static func verify() throws {
        let original = Agent(access: .automatic, name: "Research")
        var bot = ChatBot()
        bot.copyInstructions(from: original)
        precondition(bot.id != original.id && bot.identity.access == .ask)
        let first = Turn(prompt: "Question", model: "Fixture", reply: "Answer", status: "Completed")
        let latest = Turn(prompt: "Next", model: "Fixture")
        var local = Conversation(bot: true, botID: bot.id, agent: bot.identity, turns: [first, latest])
        let photo = UUID()
        local.assignment = .init(room: UUID(), message: UUID())
        local.followUps = [.init(text: "Later", photos: [photo])]
        let restored = try JSONDecoder().decode(Conversation.self, from: JSONEncoder().encode(local))
        precondition(restored.isBot && !restored.isChannel && restored.completedMessages.count == 2)
        precondition(restored.followUps?.first?.photos == [photo])
        precondition(restored.followUps?.first?.id == local.followUps?.first?.id)
        let branch = restored.branch(before: latest.id)
        precondition(branch?.followUps == nil && branch?.assignment == nil)
        precondition(restored.assignment?.message == local.assignment?.message)
        precondition(branch?.botID == bot.id && branch?.id != local.id && branch?.turns.first?.copiedFrom == first.id)
        var channel = Conversation(bot: true, agent: bot.identity, turns: [first, latest])
        precondition(channel.isChannel && channel.completedMessages.isEmpty && channel.branch(before: latest.id) == nil)
        channel.turns[0].delivery = "Delivery unconfirmed"
        precondition(channel.turns[0].activityStatus == "Delivery unconfirmed" && channel.completedMessages.isEmpty)
        channel.turns[0].delivery = "Sent"
        precondition(channel.completedMessages.count == 2)
        let room = try GroupChecks.verify()
        let newer = Conversation(bot: true, botID: bot.id, agent: bot.identity)
        let inbox = BotInbox(bots: [bot], rooms: [room], chats: [newer, local, channel], query: "question")
        precondition(inbox.hits.count == 2)
        precondition(inbox.hits.contains { $0.destination == .chat(bot.id, session: local.id, focus: local.turns[0].id) })
        precondition(inbox.hits.contains { $0.destination == .group(room.id, focus: room.messages.first?.id) })
        let all = BotInbox(bots: [bot], rooms: [room], chats: [local], query: "")
        precondition(all.entries.first?.id == room.id && all.hits.isEmpty)
        let account = TelegramAPI.Identity.Account(id: 77, username: "Helper", active_usernames: ["Alias"])
        let unnamed = try JSONDecoder().decode(TelegramAPI.Identity.self, from: Data(#"{"result":{"id":44}}"#.utf8))
        precondition(unnamed.result.handles.isEmpty)
        func prompt(_ text: String, owner: Int64 = 42, reply: Int64? = nil) -> String? {
            let message = TelegramAPI.Batch.Update.Message(
                from: .init(id: 42), message_id: 7, message_thread_id: 34, is_topic_message: true,
                reply_to_message: reply.map { .init(from: .init(id: $0)) }, chat: .init(id: -1, type: "group"),
                text: text, date: 1)
            return message.prompt(owner: owner, group: -1, account: account)
        }
        precondition(prompt("@HELPER, hello") == "hello" && prompt("/tact@Helper hello") == "hello")
        precondition(prompt("@alias hello") == "hello" && prompt("@aliasTwo hello") == nil)
        precondition(prompt("@Helper2 hello") == nil && prompt("/tact hi", owner: 11) == nil)
        precondition(prompt("followup", reply: 77) == "followup" && prompt("other", reply: 88) == nil)
        print("Private bot identity, history, branches, mentions and channel boundaries passed")
    }
}
