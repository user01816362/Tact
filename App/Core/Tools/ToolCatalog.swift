import Foundation

struct ToolSpec: Identifiable {
    let id: String
    let title: String
    let detail: String
    let fields: [String]

    init(_ id: String, _ title: String, _ detail: String, _ fields: [String]) {
        self.id = id
        self.title = title
        self.detail = detail
        self.fields = fields
    }

    var definition: [String: Any] {
        let properties = Dictionary(uniqueKeysWithValues: fields.map { ($0, ["type": "string"]) })
        let function: [String: Any] = [
            "name": id, "description": detail,
            "parameters": ["type": "object", "properties": properties, "required": fields, "additionalProperties": false]
        ]
        return ["type": "function", "function": function]
    }

    static var available: [ToolSpec] {
        var tools = [
            ToolSpec("delegate", "Delegate work", "Ask up to three independent assistants at once. Separate assignments with a line containing --- . Once per turn. They have no tools.", ["tasks"]),
            ToolSpec("list_files", "List files", "List files in this agent's workspace.", []),
            ToolSpec("read_file", "Read files", "Read a UTF-8 workspace file.", ["name"]),
            ToolSpec("write_file", "Write files", "Create or replace a UTF-8 workspace file.", ["name", "text"]),
            ToolSpec("remember", "Replace memory", "Replace persistent memory for this agent.", ["text"]),
            ToolSpec("recall", "Read memory", "Read persistent memory for this agent.", [])
        ]
        if StudioInstallation.current.isComplete {
            tools.append(ToolSpec("check_swift_syntax", "Check Swift syntax",
                                  "Parse a Swift file in this workspace without running it.", ["name"]))
        }
        return tools
    }
}

extension Agent {
    // Older conversations retain their original upper bound. Changes can revoke access immediately.
    func restricted(by current: Agent?) -> Agent {
        var result = self
        let original = access ?? .off
        let live = current?.access ?? .off
        result.access = original == .off || live == .off ? .off :
            (original == .automatic && live == .automatic ? .automatic : .ask)
        result.disabledTools = (disabledTools ?? []).union(current?.disabledTools ?? [])
        return result
    }

    var permittedTools: [ToolSpec] {
        guard (access ?? .off) != .off else { return [] }
        return ToolSpec.available.filter { disabledTools?.contains($0.id) != true }
    }

    func permits(_ call: ModelReply.Call) -> Bool {
        guard let spec = permittedTools.first(where: { $0.id == call.operation }),
              Set(spec.fields) == Set(call.arguments.keys) else { return false }
        if call.arguments["name"]?.lowercased() == "memory.md" {
            let required = call.operation == "write_file" ? "remember" : "recall"
            return disabledTools?.contains(required) != true
        }
        return true
    }
}

extension RunRecovery {
    func canResume(with agent: Agent) -> Bool {
        if chatOnly == true { return exchanges.isEmpty }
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
