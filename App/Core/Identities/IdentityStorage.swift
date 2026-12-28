import Foundation

extension Workspace {
    func folder(for owner: Identity) -> URL {
        let collection = owner.isBot ? "Bots" : "Agents"
        return root.appending(path: collection).appending(path: owner.id.uuidString)
    }

    // Previous releases gave every identity its own UUID directory under Agents.
    // Move a bot's directory intact. Never merge directories or fall back to another owner's data.
    func migrateBotFolders() throws {
        let manager = FileManager.default
        for bot in data.bots ?? [] {
            let prior = folder(for: .agent(bot.id))
            guard manager.fileExists(atPath: prior.path) else { continue }
            let next = folder(for: .bot(bot.id))
            let info = try prior.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
            guard info.isSymbolicLink != true, info.isDirectory == true,
                  !manager.fileExists(atPath: next.path) else { throw Provider.Failure.storage }
            try manager.createDirectory(at: next.deletingLastPathComponent(), withIntermediateDirectories: true)
            try manager.moveItem(at: prior, to: next)
        }
    }

    @discardableResult
    func saveAgent(_ agent: Agent) -> Bool {
        guard data.bot(agent.id) == nil else { return false }
        let old = data.agents
        if let index = old.firstIndex(where: { $0.id == agent.id }) {
            data.agents[index] = agent
        } else {
            data.agents.append(agent)
        }
        guard save() else { data.agents = old; return false }
        return true
    }

    func updateIdentity(_ owner: Identity, change: (inout Agent) -> Void) -> Bool {
        guard var value = owner.resolve(in: data) else { return false }
        change(&value)
        guard value.id == owner.id else { return false }
        if owner.isBot {
            guard var bot = data.bot(owner.id) else { return false }
            bot.identity = value
            return saveBot(bot)
        }
        return saveAgent(value)
    }
}
