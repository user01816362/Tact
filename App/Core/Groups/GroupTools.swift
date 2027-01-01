import Foundation

extension Workspace {
    // Group calls have no path to an identity's private tools, memory or credentials.
    func groupReply(provider: Provider, history: [[String: String]], branch: [RoomMessage],
                    room: BotRoom, index: Int, row: Int, speaker: Agent, tools: Bool) async throws {
        let permitted = tools && (speaker.access ?? .off) != .off && provider.selectedModel?.allowsTools == true
        let specs = [
            ToolSpec("search_discussion", "Search discussion", "Find text in the current shared discussion branch.", ["query"]),
            ToolSpec("read_shared_notes", "Read shared notes", "Read the current group's shared notes.", [])
        ]
        var state = RunRecovery(endpoint: provider.endpoint)
        let limit = permitted ? min(2, max(0, (data.budgets?[speaker.id]?.roundLimit ?? 10) - 1)) : 0
        var reports: [TokenUsage] = []
        for attempt in 0...limit {
            try Task.checkCancellation()
            guard running == room.id, data.rooms?.indices.contains(index) == true, data.rooms?[index].id == room.id,
                  data.bot(speaker.id)?.paused == false, data.bot(speaker.id)?.identity == speaker,
                  data.provider(for: speaker.id) == provider else { throw Provider.Failure.changed }
            let available = attempt < limit ? specs : []
            let payload = try provider.payload(history: history, recovery: state, tools: available,
                                               stream: available.isEmpty || provider.streamTools != false)
            let reply = try await provider.completion(payload, observe: retryObserver(for: room.id), reasoning: reasoningObserver(room.id)) { chunk in
                await self.addFragment(chunk, room: index, row: row)
            }
            try Task.checkCancellation()
            if let usage = reply.usage { reports.append(usage) }
            data.rooms?[index].messages[row].usage = TokenUsage.sum(reports)
            if reply.calls.isEmpty {
                data.rooms?[index].messages[row].body = reply.content
                return
            }
            try state.validate(reply.calls)
            guard reply.calls.count <= 2 else { throw Provider.Failure.limit }
            var actions: [RunRecovery.Exchange.Result] = []
            for call in reply.calls {
                guard let spec = available.first(where: { $0.id == call.operation }),
                      Set(call.arguments.keys) == Set(spec.fields) else { throw Provider.Failure.changed }
                let result = call.operation == "read_shared_notes" ?
                    String((room.space?.current?.text ?? "No notes").prefix(12000)) :
                    RoomMessage.search(call.arguments["query"] ?? "", in: branch)
                actions.append(.init(id: call.id, operation: call.operation, input: call.input, output: result))
                var log = data.rooms?[index].messages[row].groupActions ?? []
                log.append(call.operation)
                data.rooms?[index].messages[row].groupActions = log
            }
            state.exchanges.append(.init(content: reply.content, actions: actions))
            data.rooms?[index].messages[row].body = ""
            guard save() else { throw Provider.Failure.storage }
        }
    }

    func acceptDraft(_ message: RoomMessage, roomID: UUID) {
        guard running == nil, let i = data.rooms?.firstIndex(where: { $0.id == roomID }),
              let room = data.rooms?[i], let j = room.messages.firstIndex(where: { $0.id == message.id }),
              let draft = message.parent, message.stage?.reviewing == true,
              message.state == "Completed", message.acceptedDraft == nil,
              room.messages.last(where: { $0.task == message.task })?.id == message.id,
              let original = room.messages.first(where: { $0.id == draft && $0.task == message.task }),
              original.state == "Completed", original.author != message.author,
              !original.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        data.rooms?[i].messages[j].acceptedDraft = draft
        if !save() { data.rooms?[i].messages[j].acceptedDraft = nil }
    }

    func addFragment(_ fragment: String, room: Int, row: Int) {
        data.rooms?[room].messages[row].body += fragment
    }
}
