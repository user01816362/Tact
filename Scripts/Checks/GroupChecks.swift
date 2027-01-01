import Foundation

enum GroupChecks {
    @discardableResult
    static func verify() throws -> BotRoom {
        precondition(TeamStage.verdict("APPROVE\nReady") == .approve)
        precondition(TeamStage.verdict("REVISE\nMissing tests") == .revise)
        precondition(TeamStage.verdict("Do not APPROVE") == .undecided)
        let sample = RoomMessage(task: UUID(), author: nil, speaker: "Test", parent: nil,
                                 retryOf: nil, body: "Shared findings")
        var incomplete = sample
        incomplete.state = "Failed"
        incomplete.body = "Shared secret"
        let matches = RoomMessage.search("shared", in: [sample, incomplete])
        precondition(matches.contains("findings") && !matches.contains("secret"))
        var timer = ScheduledPrompt(owner: UUID(), bot: true, instructions: "", endpoint: "", model: "",
                                    prompt: "Check", date: Date(timeIntervalSince1970: 0), frequency: .hourly)
        timer.paused = true
        precondition(!timer.eligible(at: Date(timeIntervalSince1970: 5)))
        precondition(timer.next(after: Date(timeIntervalSince1970: 7300))?.date == Date(timeIntervalSince1970: 10800))
        let woke = Date(timeIntervalSince1970: 7300)
        precondition(!timer.pending(at: woke) && timer.occurrence(at: woke) == nil)
        timer.paused = false
        precondition(timer.occurrence(at: woke)?.date == Date(timeIntervalSince1970: 7200))
        precondition(timer.occurrence(at: Date(timeIntervalSince1970: 7500))?.date == Date(timeIntervalSince1970: 10800))
        timer.frequency = .once
        let boundary = Date(timeIntervalSince1970: 300)
        precondition(!timer.pending(at: boundary) && timer.occurrence(at: boundary) == nil)
        timer.background = true
        precondition(timer.pending(at: boundary) && timer.eligible(at: boundary))
        precondition(!timer.pending(at: Date(timeIntervalSince1970: 3600)))
        timer.blocked = true
        precondition(!timer.pending(at: boundary) && timer.occurrence(at: boundary) == nil)
        var space = SharedSpace()
        precondition(space.publish("Initial", replacing: nil))
        precondition(!space.publish("Stale", replacing: nil))
        for i in 1...13 {
            let base = space.current?.id
            precondition(space.publish(String(i), replacing: base))
        }
        precondition(space.revisions.count == 12 && space.current?.text == "13")
        let original = Agent(name: "Research")
        var bot = ChatBot()
        bot.copyInstructions(from: original)
        let other = Agent(name: "Research Desk")
        let members = [original, other]
        var setup = GroupSetup(including: original.id)
        precondition(!setup.valid)
        setup.toggle(other.id)
        precondition(setup.valid && setup.suggestedName(members) == "Research & Research Desk")
        setup.toggle(original.id)
        setup.toggle(original.id)
        precondition(setup.members == [other.id, original.id])
        for _ in 0..<7 { setup.toggle(UUID()) }
        precondition(setup.valid && setup.members.count == 6)
        setup.members = [other.id, other.id]
        precondition(!setup.valid)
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
        var target = BotRoom(name: "Review", members: order, leader: other.id)
        precondition(!target.receive(first, from: target.id))
        precondition(target.receive(first, from: room.id))
        precondition(!target.receive(first, from: room.id) && target.messages.isEmpty)
        let delivery = target.deliveries![0].id
        precondition(!target.resolve(delivery, from: room, accept: true, by: original.id))
        precondition(target.deliveries?[0].pending == true)
        precondition(target.resolve(delivery, from: room, accept: true, by: other.id))
        precondition(target.deliveries?[0].reviewedBy == other.id && target.deliveries?[0].reviewedAt != nil)
        precondition(!target.resolve(delivery, from: room, accept: true))
        precondition(target.messages.count == 1 && target.messages[0].delivery == delivery)
        precondition(target.receive(retry, from: room.id))
        let declined = target.deliveries![1].id
        precondition(target.resolve(declined, from: room, accept: false))
        precondition(!target.resolve(declined, from: room, accept: true))
        precondition(target.messages.count == 1)
        var edited = GroupSetup(room: target)
        edited.toggle(other.id)
        precondition(edited.leader == nil)
        var legacy = room
        legacy.pinned = nil
        let decoded = try JSONDecoder().decode(BotRoom.self, from: JSONEncoder().encode(legacy))
        precondition(decoded.id == room.id && decoded.pinned == nil && decoded.messages.first?.quoted == nil)
        precondition(decoded.messages.last?.retryOf == first.id)
        var loop = RoomMessage(task: task, author: nil, speaker: "You", parent: task, retryOf: nil, body: "Loop")
        loop.id = task
        precondition(RoomMessage.branch(endingAt: task, in: [loop]).count == 1)
        print("Group setup, addressing, order, branch isolation and legacy decoding passed")
        return room
    }
}
