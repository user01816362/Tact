import Foundation

@MainActor
enum BotScenario {
    static func verify() async throws {
        let profile = UUID()
        let workspace = Workspace(profile: profile)
        let provider = Provider(namespace: profile, endpoint: "https://fixture.invalid/completions", model: "fixture")
        workspace.data.provider = provider
        try provider.save("local-simulator-fixture")
        defer { try? provider.save("") }
        let bot = ChatBot(identity: Agent(access: .ask, name: "Test"))
        precondition(workspace.saveBot(bot))
        workspace.drafts[bot.id] = "Write one note"
        guard let id = workspace.sendToBot(bot.id, session: nil) else { fatalError("Bot did not launch") }
        for _ in 0..<200 {
            if workspace.review != nil || workspace.running == nil { break }
            try await Task.sleep(for: .milliseconds(25))
        }
        precondition(workspace.review?.step.operation == "write_file")
        let file = AgentTools(id: bot.id, base: workspace.root).root.appending(path: "Note.txt")
        precondition(!FileManager.default.fileExists(atPath: file.path))
        workspace.decide(true)
        await workspace.task?.value
        let contents = try String(contentsOf: file, encoding: .utf8)
        precondition(contents == "Once")
        let reopened = Workspace(profile: profile)
        guard let failed = reopened.data.sessions(for: bot.id).first?.turns.last else { fatalError("Bot history lost") }
        precondition(failed.status == "Failed" && failed.recovery?.exchanges.count == 1)
        precondition(reopened.chat == nil && reopened.data.sessions(for: UUID()).isEmpty)
        reopened.resume(failed.id)
        await reopened.task?.value
        let finished = reopened.data.chats.first { $0.id == id }?.turns.last
        precondition(finished?.status == "Completed" && finished?.reply == "Saved once.")
        precondition(finished?.steps?.count == 1 && finished?.recovery == nil && finished?.delivery == nil)
        precondition(FixtureTransport.calls.withLock { $0 } == 3)
        try await checkGroup(in: reopened, bot: bot)
        try await checkChannel()
        try await checkCustomProvider()
        try checkPluginIsolation()
    }

    private static func checkGroup(in workspace: Workspace, bot: ChatBot) async throws {
        let provider = Provider(namespace: workspace.profile, endpoint: "https://fixture.invalid/group", model: "fixture")
        workspace.data.provider = provider
        try provider.save("local-simulator-fixture")
        defer { try? provider.save("") }
        let editor = ChatBot(identity: Agent(name: "Editor"), model: "short", modelEndpoint: provider.endpoint)
        var observer = ChatBot(identity: Agent(name: "Observer"))
        precondition(workspace.saveBot(editor) && workspace.saveBot(observer))
        var setup = GroupSetup(including: bot.id)
        setup.toggle(editor.id)
        setup.toggle(observer.id)
        guard let id = workspace.saveGroup(setup) else { fatalError("Missing group") }
        let order = [editor.id, bot.id]
        workspace.discuss(roomID: id, text: "Draft a note", targets: order, replyingTo: nil, retry: nil, rounds: 2)
        precondition(workspace.activeSpeakers == Set(order))
        observer.paused = true
        precondition(workspace.saveBot(observer))
        await workspace.task?.value
        guard let room = workspace.data.rooms?.first(where: { $0.id == id }) else { fatalError("Lost group") }
        precondition(room.messages.count == 5 && room.messages.allSatisfy { $0.state == "Completed" })
        precondition(room.messages.compactMap(\.author) == order + order && Set(room.messages.map(\.task)).count == 1)
        precondition(room.messages.first?.recipientNames == ["Editor", "Test"])
        precondition(room.messages.compactMap(\.model) == ["short", "fixture", "short", "fixture"])
        let first = room.messages[1]
        workspace.discuss(roomID: id, text: "@Editor, shorten it", targets: [], replyingTo: first.id, retry: nil, rounds: 3)
        await workspace.task?.value
        guard let answer = workspace.data.rooms?.first?.messages.last else { fatalError("No reply") }
        precondition(answer.author == editor.id && answer.state == "Completed")
        workspace.discuss(roomID: id, text: "", targets: [editor.id], replyingTo: answer.parent, retry: answer.id, rounds: 1)
        await workspace.task?.value
        var edit = GroupSetup(room: room)
        edit.name = "Opening"
        edit.toggle(observer.id)
        precondition(workspace.saveGroup(edit) == id)
        workspace.togglePin(room)
        let saved = Workspace(profile: workspace.profile)
        guard let restored = saved.data.rooms?.first, let last = restored.messages.last else { fatalError("Group lost") }
        precondition(restored.name == "Opening" && restored.pinned == true && restored.messages.count == 8)
        precondition(restored.messages[5].quoted == true && last.retryOf == answer.id && last.state == "Completed")
        let context = RoomMessage.branch(endingAt: last.id, in: restored.messages)
        precondition(context.map(\.id) == [last.id, restored.messages[5].id, first.id, room.messages[0].id])
        precondition(saved.data.sessions(for: editor.id).isEmpty)
    }

    private static func checkPluginIsolation() throws {
        let workspace = Workspace(profile: UUID())
        let owner = workspace.chatAgent.id
        let tool = PluginServer.Tool(id: UUID(), name: "test", summary: "Read example", schema: "{}")
        var draft = ServerDraft()
        draft.endpoint = "https://fixture.invalid/mcp"
        draft.name = "Example"
        draft.token = "local-plugin-fixture"
        draft.apply(.init(tools: [tool], skipped: 0))
        precondition(!draft.canSave)
        draft.selected.insert(tool.id)
        try workspace.savePlugin(for: owner, draft: draft)
        let restored = Workspace(profile: workspace.profile)
        guard let server = restored.pluginOwner(owner)?.pluginServers?.first else { fatalError("Missing plugin") }
        let credential = PluginCredential(profile: workspace.profile, owner: owner, server: server)
        let stored = try credential.read()
        precondition(stored == draft.token)
        let archive = try JSONEncoder().encode(restored.data)
        precondition(archive.range(of: Data(draft.token.utf8)) == nil)
        precondition((try? PluginCredential(profile: workspace.profile, owner: UUID(), server: server).read()) == nil)
        precondition((try? PluginCredential(profile: UUID(), owner: owner, server: server).read()) == nil)
        try restored.removePlugin(for: owner, server: server)
        precondition((try? credential.read()) == nil)
    }

    private static func checkCustomProvider() async throws {
        let workspace = Workspace(profile: UUID())
        let owner = workspace.chatAgent.id
        var provider = Provider(namespace: workspace.profile, endpoint: "https://fixture.invalid/custom/v1/chat/completions")
        let options = try await provider.models(token: "test")
        precondition(options.map(\.id) == ["custom"])
        provider.select(options[0])
        provider.name = "Example"
        try workspace.saveConnection(provider, token: "test", replacing: nil)
        defer { try? provider.save("") }
        var choice = provider
        choice.manualContextLimit = 100
        precondition(workspace.selectModel(choice, for: owner))
        let photo = ImageAttachment(jpeg: Data([1, 2, 3]))
        workspace.images[owner] = [photo]
        workspace.send()
        await workspace.task?.value
        guard let chat = workspace.chat, let first = chat.turns.first else { fatalError("Lost photo") }
        precondition(first.imageIDs == [photo.id] && first.usage?.total == 85)
        workspace.setCompaction(chat.id, automatic: true)
        workspace.draft = "Follow up"
        workspace.send()
        await workspace.task?.value
        await workspace.task?.value
        let restored = Workspace(profile: workspace.profile)
        guard let saved = restored.chat else { fatalError("Lost archive") }
        precondition(saved.turns.count == 2 && saved.summary?.through == first.id && saved.reportedUsage?.total == 255)
        precondition(saved.messages(before: nil).count == 3 && restored.data.provider(for: owner).contextLimit == 100)
        restored.branch(first, retry: false)
        guard let branch = restored.selected else { fatalError("Missing branch") }
        precondition(restored.images[branch]?.first?.jpeg == photo.jpeg)
        restored.clearHistory()
        precondition(!FileManager.default.fileExists(atPath: restored.attachments.appending(path: photo.id.uuidString + ".jpg").path))
        try restored.removeConnection(provider)
        precondition(restored.data.connections.isEmpty && restored.data.provider(for: owner).model.isEmpty)
    }

    private static func checkChannel() async throws {
        let api = TelegramAPI(token: "77:simulator")
        let account = try await api.identity()
        precondition(account.id == 77)
        let route = BotRoute(account: "77", sender: 42, chat: -1, endpoint: "fixture", topic: 5)
        let receipt = try await api.send("test", route: route, replyingTo: 4)
        precondition(receipt == 123)
        let file = try await api.read(.init(file_id: "local", file_size: 4))
        precondition(file == "Note")
        let turn = Turn(prompt: "Question", model: "model", delivery: "Sent", sourceMessageID: 4,
                        receiptIDs: [receipt], reply: "Answer", status: "Completed")
        let actions: [TelegramAPI.Action] = [.edit, .like, .unlike, .document, .delete]
        for action in actions {
            try await api.perform(action, route: route, turn: turn, replacement: "Correction")
        }
    }
}
