import Foundation

// Only completed exchanges are eligible for replay as model context. No API key or request headers.
struct RunRecovery: Codable, Sendable {
    struct Exchange: Codable, Sendable {
        struct Result: Codable, Sendable {
            let id: String
            let operation: String
            let input: String
            let output: String

            var message: [String: Any] {
                ["id": id, "type": "function", "function": ["name": operation, "arguments": input]]
            }
        }

        let content: String
        let actions: [Result]
        var guidance: String?
    }

    // Store only an unapproved proposal. Reconstruct arguments from the displayed input.
    struct Proposal: Codable, Sendable {
        let content: String
        let id: String
        let operation: String
        let input: String

        func reply() throws -> ModelReply {
            let arguments = try JSONDecoder().decode([String: String].self, from: Data(input.utf8))
            return ModelReply(content: content, calls: [.init(id: id, operation: operation, input: input, arguments: arguments)])
        }
    }
    var proposal: Proposal?
    let endpoint: String
    var chatOnly: Bool?
    var exchanges: [Exchange] = []

    var prefix: String {
        exchanges.reduce(into: "") { result, exchange in
            if !exchange.content.isEmpty { result += exchange.content + "\n\n" }
        }
    }

    var delegated: Bool {
        exchanges.contains { $0.actions.contains { $0.operation == "delegate" || $0.operation == "delegate_research" } }
    }

    func messages(after history: [[String: String]]) -> [[String: Any]] {
        var messages: [[String: Any]] = history
        for exchange in exchanges {
            messages.append(["role": "assistant", "content": exchange.content,
                             "tool_calls": exchange.actions.map(\.message)])
            for action in exchange.actions {
                messages.append(["role": "tool", "tool_call_id": action.id, "content": action.output])
            }
            if let guidance = exchange.guidance {
                messages.append(["role": "user", "content": guidance])
            }
        }
        return messages
    }

    private struct Write: Hashable {
        let name: String
        let text: String

        init?(_ operation: String, _ arguments: [String: String]) {
            if (ToolSpec.repositoryWrites.contains(operation) || operation == "ssh_exec" || operation.hasPrefix("team_") || operation == "create_bot"), let data = try? JSONSerialization.data(withJSONObject: arguments, options: [.sortedKeys]) {
                name = operation
                text = data.base64EncodedString()
                return
            }
            if operation.hasPrefix("mcp_"), let payload = arguments["arguments"],
               let normalized = PluginServer.canonicalArguments(payload) {
                name = operation
                text = normalized.base64EncodedString()
                return
            }
            guard let text = arguments["text"] else { return nil }
            switch operation {
            case "remember": name = "memory.md"
            case "write_file": name = (arguments["name"] ?? "").lowercased()
            default: return nil
            }
            self.text = text
        }
    }

    func validate(_ calls: [ModelReply.Call]) throws {
        let previous = exchanges.flatMap(\.actions)
        guard previous.count + calls.count <= 24 else { throw Provider.Failure.limit }
        let delegations = calls.filter { $0.operation == "delegate" || $0.operation == "delegate_research" }
        guard delegations.count <= (delegated ? 0 : 1) else { throw Provider.Failure.duplicate }
        var ids = Set(previous.map(\.id))
        var writes = Set<Write>()
        for entry in previous {
            let args = try JSONDecoder().decode([String: String].self, from: Data(entry.input.utf8))
            if let write = Write(entry.operation, args) { writes.insert(write) }
        }
        for call in calls {
            guard ids.insert(call.id).inserted else { throw Provider.Failure.duplicate }
            if let write = Write(call.operation, call.arguments), !writes.insert(write).inserted {
                throw Provider.Failure.duplicate
            }
        }
    }
}
