import Foundation

extension Workspace {
    func pluginOwner(_ id: UUID) -> Agent? {
        data.participants.first { $0.id == id }
    }

    func saveToolAccess(_ agent: Agent) {
        guard var latest = pluginOwner(agent.id) else { return }
        latest.access = agent.access
        latest.disabledTools = agent.disabledTools
        do { try savePluginOwner(latest) }
        catch { issue = error.localizedDescription }
    }

    func discoverPlugins(for owner: UUID, draft: ServerDraft) async throws -> MCPClient.Catalog {
        let token: String
        if draft.keepLogin {
            guard draft.sameAccount, let saved = draft.original,
                  pluginOwner(owner)?.pluginServers?.contains(saved) == true else {
                throw MCPProtocol.Failure.secret
            }
            token = try PluginCredential(profile: profile, owner: owner, server: saved).read()
        } else {
            token = draft.token
        }
        let catalog = try await MCPClient(endpoint: draft.address, token: token).discover()
        guard token.isEmpty || catalog.tools.allSatisfy({
            !$0.name.contains(token) && !$0.summary.contains(token) && !$0.schema.contains(token)
        }) else { throw MCPProtocol.Failure.invalid }
        return catalog
    }

    func savePlugin(for owner: UUID, draft: ServerDraft) throws {
        let server = try draft.server()
        guard var agent = pluginOwner(owner) else { throw Provider.Failure.changed }
        var servers = agent.pluginServers ?? []
        if let original = draft.original {
            guard let index = servers.firstIndex(of: original) else { throw Provider.Failure.changed }
            servers[index] = server
        } else {
            servers.append(server)
        }
        guard servers.count <= PluginServer.maximumServers else { throw MCPProtocol.Failure.limit }
        let credential = PluginCredential(profile: profile, owner: owner, server: server)
        if !draft.sameAccount { try credential.insert(draft.token) }
        agent.pluginServers = servers
        do {
            try savePluginOwner(agent)
        } catch {
            if !draft.sameAccount { try credential.remove() }
            throw error
        }
        if let original = draft.original, original.id != server.id {
            retireCredential(for: owner, server: original)
        }
    }

    func removePlugin(for owner: UUID, server: PluginServer) throws {
        guard var agent = pluginOwner(owner), agent.pluginServers?.contains(server) == true else {
            throw Provider.Failure.changed
        }
        agent.pluginServers?.removeAll { $0.id == server.id }
        try savePluginOwner(agent)
        retireCredential(for: owner, server: server)
    }

    private func retireCredential(for owner: UUID, server: PluginServer) {
        do { try PluginCredential(profile: profile, owner: owner, server: server).remove() }
        catch { issue = String(localized: "The connection was removed, but its token could not be deleted from Keychain.") }
    }

    private func savePluginOwner(_ owner: Agent) throws {
        if var bot = data.bot(owner.id) {
            bot.identity = owner
            guard saveBot(bot) else { throw Provider.Failure.storage }
        } else if let index = data.agents.firstIndex(where: { $0.id == owner.id }) {
            let saved = data.agents[index]
            data.agents[index] = owner
            guard save() else {
                data.agents[index] = saved
                throw Provider.Failure.storage
            }
        } else { throw Provider.Failure.changed }
    }
}
