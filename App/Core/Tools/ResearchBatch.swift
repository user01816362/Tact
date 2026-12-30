import Foundation

extension Workspace {
    // Serialize scoped reads so the parent conversation has only one outstanding approval.
    func researchBatch(_ input: String, step: inout ToolStep, owner: Identity, chat: UUID,
                       agent: Agent, provider: Provider, tools: AgentTools) async throws -> ToolOutput {
        let tasks = input.components(separatedBy: "\n---\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard (1...3).contains(tasks.count), tasks.allSatisfy({ !$0.isEmpty }),
              input.utf8.count <= 8192 else { return .failure("Supply one to three research tasks.") }
        step.children = tasks.map { .init(title: String($0.prefix(100)), state: .waiting) }
        var answers = [String]()
        var failed = false
        for (index, task) in tasks.enumerated() {
            try Task.checkCancellation()
            guard activeRun(chat), effectiveAgent(agent).permittedTools.contains(where: { $0.id == step.operation }),
                  data.provider(for: owner.id) == provider else { throw Provider.Failure.changed }
            step.children?[index].state = .running
            guard record(step, conversation: chat) else { throw Provider.Failure.storage }
            do {
                let value = try await researchAssignment(task, owner: owner, chat: chat, agent: agent,
                                                         provider: provider, tools: tools)
                step.children?[index].state = value.failed ? .failed : .completed
                if value.failed { step.children?[index].failure = String(value.text.prefix(300)) }
                failed = failed || value.failed
                answers.append("Assignment \(index + 1)\n" + value.text)
            } catch {
                step.children?[index].state = Task.isCancelled ? .stopped : .failed
                throw error
            }
            guard record(step, conversation: chat) else { throw Provider.Failure.storage }
        }
        return ToolOutput(text: answers.joined(separator: "\n\n"), failed: failed)
    }
}
