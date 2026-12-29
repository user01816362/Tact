import Foundation

extension Workspace {
    func teamTool(_ call: ModelReply.Call, owner: Identity, conversation: UUID) -> ToolOutput {
        guard data.chats.contains(where: { $0.id == conversation && owner.owns($0) }) else {
            return .failure("Team tools require a private chat.")
        }
        let fields = call.arguments
        if call.operation == "create_bot" {
            return createAssistant(fields)
        }
        guard owner.isBot else { return .failure("Only group leaders can manage a group.") }
        let groups = data.rooms ?? []
        let led = groups.filter { $0.leader == owner.id && $0.members.contains(owner.id) }
        guard !led.isEmpty else { return .failure("No group assigned to this leader.") }
        if call.operation == "team_directory" {
            return directory(groups: groups, led: led)
        }
        guard let room = led.first(where: { $0.id == UUID(uuidString: fields["group"] ?? "") }) else {
            return .failure("Choose a group you lead.")
        }
        switch call.operation {
        case "team_invite":
            guard let id = UUID(uuidString: fields["bot"] ?? ""), data.bot(id)?.paused == false,
                  !room.members.contains(id), room.members.count < 6 else { return .failure("Cannot add this member.") }
            var setup = GroupSetup(room: room)
            setup.toggle(id)
            guard saveGroup(setup) != nil else { return .failure("Membership change failed.") }
            return .success("Added bot \(id) to group \(room.id).")
        case "team_forward":
            guard let target = UUID(uuidString: fields["destination"] ?? ""),
                  let message = room.messages.first(where: {
                      $0.id == UUID(uuidString: fields["message"] ?? "") && $0.author == owner.id
                  }), routeMessage(message.id, from: room.id, to: target, by: owner.id) else {
                return .failure("Choose your own completed reply and a different group that has not received it.")
            }
            return .success("Queued in group inbox \(target).")
        case "team_review":
            let action = fields["decision"]
            guard action == "accept" || action == "decline",
                  let item = room.deliveries?.first(where: {
                      $0.pending && $0.id == UUID(uuidString: fields["delivery"] ?? "")
                  }), reviewDelivery(item, in: room.id, accept: action == "accept", by: owner.id) else {
                return .failure("Delivery unavailable or invalid decision.")
            }
            return .success("Recorded decision on delivery \(item.id).")
        default: return .failure("Unknown team operation.")
        }
    }

    private func createAssistant(_ fields: [String: String]) -> ToolOutput {
        let label = (fields["title"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let instructions = (fields["instructions"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...80).contains(label.count), !label.contains(where: { $0.isNewline }),
              (1...8192).contains(instructions.utf8.count),
              !data.botIdentities.contains(where: { $0.name.localizedCaseInsensitiveCompare(label) == .orderedSame }) else {
            return .failure("Use a unique name up to 80 characters and instructions up to 8 KiB.")
        }
        var bot = ChatBot()
        bot.identity.name = label
        bot.identity.instructions = instructions
        bot.identity.access = .off
        guard saveBot(bot) else { return .failure("Could not save the bot.") }
        return .success("Created a chat-only bot with ID \(bot.id).")
    }

    private func directory(groups: [BotRoom], led: [BotRoom]) -> ToolOutput {
        var rows = groups.prefix(100).map { "Group \($0.id) \($0.name.prefix(80))" }
        rows += data.botIdentities.prefix(100).map { "Bot \($0.id) \($0.name.prefix(80))" }
        for room in led.prefix(12) {
            rows.append("Leader of \(room.id), members \(room.members)")
            for message in room.messages.lazy.reversed().filter({ $0.author == room.leader && $0.state == "Completed" }).prefix(6) {
                rows.append("Your reply \(message.id) \(message.body.prefix(180))")
            }
            for item in (room.deliveries ?? []).lazy.filter(\.pending).prefix(6) {
                guard let source = groups.first(where: { $0.id == item.source }),
                      let original = source.messages.first(where: { $0.id == item.message }) else { continue }
                rows.append("Pending \(item.id) from \(source.id) preview \(original.body.prefix(180))")
            }
        }
        return .success(String(rows.joined(separator: "\n").prefix(32_000)))
    }
}
