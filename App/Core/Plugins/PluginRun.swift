import Foundation

extension Workspace {
    func runPlugin(call: ModelReply.Call, agent: Agent) async throws -> ToolOutput {
        let current = effectiveAgent(agent)
        guard current.permits(call), let (server, tool) = current.pluginBinding(for: call.operation),
              let arguments = call.arguments["arguments"] else { throw Provider.Failure.changed }
        let credential = PluginCredential(profile: profile, owner: agent.id, server: server)
        let token = try await credential.validToken()
        guard effectiveAgent(agent).permits(call), data.bot(agent.id)?.paused != true else {
            throw Provider.Failure.changed
        }
        let client = MCPClient(endpoint: server.endpoint, token: token)
        try Task.checkCancellation()
        let payload: MCPProtocol.Payload
        do {
            payload = try await client.call(tool, arguments: arguments)
        } catch {
            try Task.checkCancellation()
            // Stop the turn. Returning a failure to the model could prompt it to repeat a side effect.
            throw MCPProtocol.Failure.unconfirmed
        }
        try Task.checkCancellation()
        guard effectiveAgent(agent).permits(call), data.bot(agent.id)?.paused != true else {
            throw Provider.Failure.changed
        }
        // A misconfigured server might echo its own authorization token.
        guard token.isEmpty || !payload.text.contains(token) else { throw MCPProtocol.Failure.unconfirmed }
        return ToolOutput(text: payload.text, failed: payload.failed)
    }
}
