import Foundation

enum Access: String, Codable, CaseIterable {
    case off = "Chat only"
    case ask = "Ask each time"
    case automatic = "YOLO · tools"
}

struct ToolOutput: Sendable {
    let text: String
    let failed: Bool
    static func success(_ text: String) -> Self { Self(text: text, failed: false) }
    static func failure(_ text: String) -> Self { Self(text: text, failed: true) }
}

struct AgentTools: Sendable {
    let id: UUID

    let base: URL
    var root: URL { base.appending(path: "Agents/\(id.uuidString)") }

    static var definitions: [[String: Any]] {
        var specs: [(String, String, [String])] = [
            ("delegate", "Ask up to three independent assistants at once. Separate self-contained assignments with a line containing --- . Once per turn. They have no tools.", ["tasks"]),
            ("list_files", "List files in this agent's workspace", []),
            ("read_file", "Read a UTF-8 workspace file", ["name"]),
            ("write_file", "Create or replace a UTF-8 workspace file", ["name", "text"]),
            ("remember", "Replace the persistent memory for this agent", ["text"]),
            ("recall", "Read the persistent memory for this agent", [])
        ]
        if StudioInstallation.current.isComplete {
            specs.append(("check_swift_syntax", "Parse a Swift file in this workspace without running it.", ["name"]))
        }
        return specs.map { name, description, fields in
            let properties = Dictionary(uniqueKeysWithValues: fields.map { ($0, ["type": "string"]) })
            let function: [String: Any] = [
                "name": name, "description": description,
                "parameters": ["type": "object", "properties": properties, "required": fields, "additionalProperties": false]
            ]
            return ["type": "function", "function": function]
        }
    }

    func execute(_ operation: String, args: [String: String]) async throws -> ToolOutput {
        let manager = FileManager.default
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        if operation == "list_files" {
            return .success(try manager.contentsOfDirectory(atPath: root.path).sorted().joined(separator: "\n"))
        }
        let name = ["remember", "recall"].contains(operation) ? "memory.md" : args["name"] ?? ""
        guard name.wholeMatch(of: #/[a-zA-Z0-9_-][a-zA-Z0-9_.-]{0,95}/#) != nil else {
            return .failure("Use a single filename, up to 96 ASCII letters, digits, dots, underscores or hyphens.")
        }
        let file = root.appending(path: name)
        switch operation {
        case "check_swift_syntax" where StudioInstallation.current.isComplete:
            do {
                let source = try SwiftSource.read(file)
                let valid = try await SwiftParser.shared.check(source)
                return valid ? .success("Swift syntax passed. Types were not checked.") : .failure("Swift could not parse this file.")
            } catch is CancellationError {
                throw CancellationError()
            } catch { return .failure(error.localizedDescription) }
        case "read_file", "recall":
            guard manager.fileExists(atPath: file.path) else { return .failure("File does not exist.") }
            return .success(try String(contentsOf: file, encoding: .utf8))
        case "write_file", "remember":
            guard let text = args["text"], text.utf8.count <= 65536 else { return .failure("Expected text up to 64 KiB.") }
            try Data(text.utf8).write(to: file, options: [.atomic, .completeFileProtection])
            return .success("Saved \(name)")
        default: return .failure("Unsupported operation.")
        }
    }
}
