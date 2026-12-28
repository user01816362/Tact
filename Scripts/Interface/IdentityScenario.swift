import Foundation

@MainActor
enum IdentityScenario {
    static func verify() throws {
        let first = Workspace(profile: UUID())
        let source = first.chatAgent
        var bot = ChatBot()
        bot.copyInstructions(from: source)
        let other = ChatBot(identity: Agent(name: "Second"))
        precondition(first.saveBot(bot) && first.saveBot(other))
        precondition(!first.saveBot(ChatBot(identity: source)) && !first.saveAgent(bot.identity))
        let old = first.folder(for: .agent(bot.id))
        let agentRoot = first.folder(for: .agent(source.id))
        let manager = FileManager.default
        for (path, text) in [(old, "Bot"), (agentRoot, "Agent")] {
            try manager.createDirectory(at: path, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: path.appending(path: "memory.md"))
        }
        let opened = Workspace(profile: first.profile)
        let moved = opened.folder(for: .bot(bot.id))
        let agentMemory = try String(contentsOf: agentRoot.appending(path: "memory.md"), encoding: .utf8)
        let botMemory = try String(contentsOf: moved.appending(path: "memory.md"), encoding: .utf8)
        precondition(!manager.fileExists(atPath: old.path) && agentMemory == "Agent" && botMemory == "Bot")
        precondition(opened.data.identity(for: bot.id) == .bot(bot.id))
        precondition(opened.updateIdentity(.bot(bot.id)) { $0.role = "Writer" })
        precondition(opened.data.bot(bot.id)?.identity.role == "Writer" && opened.chatAgent.role == nil)
        let invalid = BotRoom(name: "Legacy", members: [source.id, bot.id])
        do {
            _ = try opened.data.groupSpeakers(invalid, text: "Hello", targets: [])
            fatalError("A group resolved a direct agent")
        } catch GroupRecipients.Issue.unavailable {}
        let privateChat = Conversation(bot: true, botID: bot.id, agent: bot.identity)
        precondition(Identity.bot(bot.id).owns(privateChat) && !Identity.agent(bot.id).owns(privateChat))
        var collision = opened.data
        collision.bots?.append(ChatBot(identity: source))
        do {
            try collision.validateIdentities()
            fatalError("Identity collision accepted")
        } catch Provider.Failure.storage {}
        precondition(!ToolDecision.deny("Try again").approved && ToolDecision.deny("No").refusal.contains("No"))
        print("Workspace migration, identity separation, bot-only groups and denial checks passed")
    }
}
