import Foundation

extension Agent {
    // Older conversations retain their original upper bound. Changes can revoke access immediately.
    func restricted(by current: Agent?) -> Agent {
        var result = self
        let original = access ?? .off
        let live = current?.access ?? .off
        result.access = original == .off || live == .off ? .off :
            (original == .plan || live == .plan ? .plan :
                (original == .automatic && live == .automatic ? .automatic : .ask))
        if browserOrigin != current?.browserOrigin { result.browserOrigin = nil }
        result.extraGrants = extraGrants?.intersection(current?.extraGrants ?? [])
        result.reviewTools = (reviewTools ?? []).union(current?.reviewTools ?? [])
        result.disabledTools = (disabledTools ?? []).union(current?.disabledTools ?? [])
        result.pluginServers = pluginServers?.compactMap { $0.restricted(by: current?.pluginServers ?? []) }
        return result
    }

    func pluginBinding(for operation: String) -> (server: PluginServer, tool: PluginServer.Tool)? {
        guard access != nil, access != .off, access != .plan, operation.hasPrefix("mcp_") else { return nil }
        for server in pluginServers ?? [] where server.enabled && server.url != nil {
            if let tool = server.tools.first(where: { $0.operation == operation }) {
                return (server, tool)
            }
        }
        return nil
    }

    func pluginTitle(for operation: String) -> String? {
        guard let (server, tool) = pluginBinding(for: operation) else { return nil }
        return server.endpoint + " · " + tool.name
    }

    var permittedTools: [ToolSpec] {
        guard (access ?? .off) != .off else { return [] }
        let remote = (pluginServers ?? []).filter { $0.enabled && $0.url != nil }.flatMap { server in
            server.tools.map { tool in
                ToolSpec(tool.operation, tool.name,
                         "External tool \(tool.name) on \(server.name). Pass arguments as a JSON object encoded in one string. "
                            + "Schema: \(tool.schema). Server description: \(tool.summary)", ["arguments"])
            }
        }
        let extra = ToolSpec.optional.filter {
            guard extraGrants?.contains($0.id) == true else { return false }
            if $0.id == "delegate_research" { return disabledTools?.contains("delegate") != true }
            if ToolSpec.pageActions.contains($0.id) {
                return allowedSite != nil && extraGrants?.contains("browser_open") == true
                    && disabledTools?.contains("browser_open") != true
            }
            return $0.id != "browser_open" || allowedSite != nil
        }
        return (ToolSpec.available + remote + extra).filter {
            disabledTools?.contains($0.id) != true && (access != .plan || ToolSpec.planning.contains($0.id)) &&
                ($0.id != "check_swift_syntax" || disabledTools?.contains("read_file") != true)
        }
    }

    var researchTools: [ToolSpec] {
        permittedTools.filter { ["list_files", "list_folder", "read_file"].contains($0.id) }
    }

    func requiresReview(_ operation: String) -> Bool {
        if ToolSpec.mandatoryReview.contains(operation) || access != .automatic || reviewTools?.contains(operation) == true { return true }
        if operation == "check_swift_syntax" { return reviewTools?.contains("read_file") == true }
        if operation == "delegate_research" { return reviewTools?.contains("delegate") == true }
        if operation == "write_file" { return reviewTools?.contains("remember") == true }
        if operation == "read_file" { return reviewTools?.contains("recall") == true }
        return false
    }

    func permits(_ call: ModelReply.Call) -> Bool {
        guard let spec = permittedTools.first(where: { $0.id == call.operation }),
              Set(spec.fields) == Set(call.arguments.keys) else { return false }
        if call.operation == "browser_open" || ToolSpec.pageActions.contains(call.operation) {
            if call.operation == "browser_scroll", !["up", "down"].contains(call.arguments["direction"] ?? "") {
                return false
            }
            guard let site = allowedSite, let address = call.arguments["url"],
                  let url = URL(string: address) else { return false }
            return site.allowsNavigation(to: url)
        }
        if call.operation.hasPrefix("mcp_") {
            guard let arguments = call.arguments["arguments"] else { return false }
            return pluginBinding(for: call.operation) != nil && PluginServer.canonicalArguments(arguments) != nil
        }
        if call.arguments["name"]?.lowercased() == "memory.md" {
            let required = call.operation == "write_file" ? "remember" : "recall"
            return disabledTools?.contains(required) != true
        }
        return true
    }
}

extension RunRecovery {
    func canResume(with agent: Agent) -> Bool {
        if chatOnly == true { return exchanges.isEmpty && proposal == nil }
        if let proposal {
            guard let reply = try? proposal.reply(), let call = reply.calls.first, agent.permits(call) else { return false }
        }
        guard !agent.permittedTools.isEmpty else { return false }
        // Stored tool results may contain files the agent no longer has permission to read.
        return exchanges.allSatisfy { exchange in
            exchange.actions.allSatisfy { action in
                guard let args = try? JSONDecoder().decode([String: String].self, from: Data(action.input.utf8))
                else { return false }
                return agent.permits(.init(id: action.id, operation: action.operation, input: action.input, arguments: args))
            }
        }
    }
}
