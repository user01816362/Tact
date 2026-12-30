import Foundation

struct AgentTools: Sendable {
    let root: URL
    var budget = RunBudget()

    func execute(_ operation: String, args: [String: String]) async throws -> ToolOutput {
        let manager = FileManager.default
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        if operation == "list_files" {
            return .success(try WorkspacePath.listing(root))
        }
        let name = ["remember", "recall"].contains(operation) ? "memory.md" : args["name"] ?? ""
        guard let file = WorkspacePath.resolve(name, under: root) else {
            return .failure("Use a relative path with up to eight simple names. Links and traversal are unavailable.")
        }
        switch operation {
        case "create_folder":
            guard name.split(separator: "/").first?.lowercased() != "memory.md" else { return .failure("Reserved memory path.") }
            try manager.createDirectory(at: file, withIntermediateDirectories: true)
            return .success("Created folder \(name)")
        case "list_folder":
            return .success(try WorkspacePath.listing(file))
        case "check_swift_syntax":
            do {
                let source = try SwiftSource.read(file)
                let findings = try await SourceDiagnostics.errors(source)
                if !findings.isEmpty { return .failure(findings.joined(separator: "\n")) }
                var valid = true
                if StudioInstallation.current.isComplete { valid = try await StudioFrontend.shared.check(source) }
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
            guard try budget.permitsWrite(root: root, path: name, bytes: text.utf8.count) else {
                return .failure("Workspace write limit reached. Ask the user to review storage.")
            }
            try Data(text.utf8).write(to: file, options: [.atomic, .completeFileProtection])
            return .success("Saved \(name)")
        default: return .failure("Unsupported operation.")
        }
    }
}
