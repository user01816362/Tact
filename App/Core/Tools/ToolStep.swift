import Foundation

struct ToolStep: Codable, Identifiable, Sendable {
    enum Permission: String, Codable { case pending, automatic, allowed, denied }
    enum State: String, Codable {
        case waiting, running, completed, declined, failed, stopped, interrupted
        var active: Bool { self == .waiting || self == .running }
    }

    var id = UUID()
    let operation: String
    let filename: String?
    var assignmentID: UUID?
    var remoteTool: String?
    var workflowRun: Int?
    var workflowRepository: String?

    var workflowURL: URL? {
        guard let name = workflowRepository, let run = workflowRun, run > 0,
              GitHubRepository(name: name, token: "")?.name == name else { return nil }
        return URL(string: "https://github.com/\(name)/actions/runs/\(run)")
    }
    var started = Date()
    var permission: Permission = .pending
    var state: State = .waiting
    var children: [Assignment]?

    struct Assignment: Codable, Identifiable, Sendable {
        var id = UUID()
        let title: String
        var state: State = .running
        var failure: String?
    }

    var isMemory: Bool { operation == "remember" || (operation == "write_file" && filename?.lowercased() == "memory.md") }

    var receivedResult: Bool?

    var expiredApproval: Bool { permission == .pending && state == .interrupted }

    var unconfirmed: Bool {
        guard receivedResult != true, permission == .allowed || permission == .automatic,
              state == .interrupted || state == .failed || state == .stopped else { return false }
        return operation == "browser_search" || operation == "ssh_exec" || operation.hasPrefix("mcp_") || ToolSpec.repositoryWrites.contains(operation)
    }

    var title: String {
        if let remoteTool { return remoteTool }
        if let tool = ToolSpec.optional.first(where: { $0.id == operation }) { return tool.title }
        if isMemory { return state == .completed ? "Memory updated" : "Replace memory" }
        switch operation {
        case "delegate": return "Delegate work"
        case "list_files": return "List files"
        case "read_file": return "Read file"
        case "write_file": return "Save file"
        case "recall": return "Read memory"
        case "check_swift_syntax": return "Check Swift syntax"
        default: return "Unknown tool"
        }
    }

    mutating func finish(_ outcome: State) {
        state = outcome
        for index in (children ?? []).indices where children?[index].state.active == true {
            children?[index].state = outcome == .failed ? .stopped : outcome
        }
    }
}
