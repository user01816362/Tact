import Foundation

struct AgentTools: Sendable {
    let root: URL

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
            guard let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 1_048_576 else {
                return .failure("Text files must be at most 1 MiB.")
            }
            return .success(try String(contentsOf: file, encoding: .utf8))
        case "write_file", "remember":
            guard let text = args["text"], text.utf8.count <= 65536 else { return .failure("Expected text up to 64 KiB.") }
            try Data(text.utf8).write(to: file, options: [.atomic, .completeFileProtection])
            return .success("Saved \(name)")
        default: return .failure("Unsupported operation.")
        }
    }
}
