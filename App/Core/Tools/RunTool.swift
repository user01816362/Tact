import Foundation

extension Workspace {
    func runTool(_ request: ToolReview, arguments: [String: String], conversation: UUID,
                 tools: AgentTools, provider: Provider, automatic: Bool,
                 permitDelegation: Bool) async throws -> ToolOutput {
        var step = request.step
        let allowed: Bool
        if automatic {
            allowed = true
            step.permission = .automatic
        } else {
            record(step, conversation: conversation)
            allowed = await withCheckedContinuation { continuation in
                notify("Approval needed")
                decision = continuation
                review = request
                presentation = .toolReview(request)
            }
            step.permission = allowed ? .allowed : .denied
        }

        do {
            try Task.checkCancellation()
            guard allowed else {
                step.finish(.declined)
                record(step, conversation: conversation)
                return .failure("Denied by user.")
            }
            step.state = .running
            record(step, conversation: conversation)
            let output: ToolOutput
            if step.operation == "delegate" {
                let tasks = (arguments["tasks"] ?? "").components(separatedBy: "\n---\n").filter { !$0.isEmpty }
                if permitDelegation, (1...3).contains(tasks.count) {
                    step.children = tasks.map { .init(title: String($0.prefix(100))) }
                    record(step, conversation: conversation)
                    let result = try await provider.delegate(tasks) { index, state in
                        step.children?[index].state = state
                        self.record(step, conversation: conversation)
                    }
                    output = .success(result)
                } else {
                    output = .failure("One delegation per turn, with one to three assignments.")
                }
            } else {
                output = try await tools.execute(step.operation, args: arguments)
                if !output.failed && (step.isMemory || step.operation == "write_file") { filesRevision += 1 }
            }
            step.finish(output.failed ? .failed : .completed)
            record(step, conversation: conversation)
            return output
        } catch {
            step.finish(Task.isCancelled ? .stopped : .failed)
            record(step, conversation: conversation)
            throw error
        }
    }

    func record(_ step: ToolStep, conversation: UUID) {
        guard let i = data.chats.firstIndex(where: { $0.id == conversation }),
              let j = data.chats[i].turns.indices.last else { return }
        var steps = data.chats[i].turns[j].steps ?? []
        if let index = steps.firstIndex(where: { $0.id == step.id }) {
            steps[index] = step
        } else {
            steps.append(step)
        }
        data.chats[i].turns[j].steps = steps
        save()
    }
}
