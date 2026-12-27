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
        try await checkChannel()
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
