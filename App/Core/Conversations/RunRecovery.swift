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
    }

    let endpoint: String
    var exchanges: [Exchange] = []

    var prefix: String {
        exchanges.reduce(into: "") { result, exchange in
            if !exchange.content.isEmpty { result += exchange.content + "\n\n" }
        }
    }

    var delegated: Bool {
        exchanges.contains { $0.actions.contains { $0.operation == "delegate" } }
    }

    func messages(after history: [[String: String]]) -> [[String: Any]] {
        var messages: [[String: Any]] = history
        for exchange in exchanges {
            messages.append(["role": "assistant", "content": exchange.content,
                             "tool_calls": exchange.actions.map(\.message)])
            for action in exchange.actions {
                messages.append(["role": "tool", "tool_call_id": action.id, "content": action.output])
            }
        }
        return messages
    }

    func validate(_ calls: [ModelReply.Call]) throws {
        let previous = exchanges.flatMap(\.actions)
        var ids = Set(previous.map(\.id))
        var writes = previous.compactMap { entry -> [String: String]? in
            guard ["write_file", "remember"].contains(entry.operation) else { return nil }
            return try? JSONDecoder().decode([String: String].self, from: Data(entry.input.utf8))
        }
        for call in calls {
            guard ids.insert(call.id).inserted else { throw Provider.Failure.duplicate }
            if ["write_file", "remember"].contains(call.operation) {
                guard !writes.contains(call.arguments) else { throw Provider.Failure.duplicate }
                writes.append(call.arguments)
            }
        }
    }
}
