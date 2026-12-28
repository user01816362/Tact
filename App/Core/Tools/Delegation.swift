import Foundation

extension Provider {
    private func child(_ assignment: String, usage: @Sendable (TokenUsage?) async -> Void) async throws -> String {
        let body = try payload(history: [
            ["role": "system", "content": "Complete the assigned part of a larger task. You have no tools or access to the parent chat. Return a concise answer and identify any missing evidence."],
            ["role": "user", "content": assignment]
        ], stream: false)
        let reply = try await completion(body, observe: nil) { _ in }
        await usage(reply.usage)
        guard reply.calls.isEmpty else { throw Failure.incomplete }
        return String(reply.content.prefix(12000))
    }

    @MainActor
    func delegate(_ assignments: [String], usage: @escaping @Sendable (TokenUsage?) async -> Void,
                  progress: (Int, ToolStep.State, String?) -> Void) async throws -> ToolOutput {
        try await Delegation.collect(assignments, execute: { try await child($0, usage: usage) }, progress: progress)
    }
}

enum Delegation {
    // Each child reports independently. A failed request must not cancel its siblings.
    @MainActor
    static func collect(_ assignments: [String],
                        execute: @escaping @Sendable (String) async throws -> String,
                        progress: (Int, ToolStep.State, String?) -> Void) async throws -> ToolOutput {
        guard (1...3).contains(assignments.count) else { throw Provider.Failure.limit }
        return try await withThrowingTaskGroup(of: (Int, ToolOutput).self) { group in
            for (index, assignment) in assignments.enumerated() {
                group.addTask {
                    try Task.checkCancellation()
                    do {
                        let text = try await execute(assignment)
                        guard !text.isEmpty else { throw Provider.Failure.incomplete }
                        return (index, .success(text))
                    } catch {
                        try Task.checkCancellation()
                        if error is CancellationError { throw error }
                        let message = (error as? Provider.Failure)?.localizedDescription ?? RunError.message(error)
                        return (index, .failure(message))
                    }
                }
            }
            var ordered = Array(repeating: "", count: assignments.count)
            var failed = false
            for try await (index, result) in group {
                try Task.checkCancellation()
                failed = failed || result.failed
                progress(index, result.failed ? .failed : .completed, result.failed ? result.text : nil)
                let title = result.failed ? "Agent \(index + 1) failed" : "Agent \(index + 1)"
                ordered[index] = "\(title)\n\(result.text)"
            }
            try Task.checkCancellation()
            return ToolOutput(text: ordered.joined(separator: "\n\n"), failed: failed)
        }
    }
}
