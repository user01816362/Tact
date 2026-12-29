import Foundation

enum AgentChecks {
    @MainActor
    static func verify() async throws {
        let automatic = Agent(access: .automatic)
        var current = automatic
        current.access = .ask
        current.disabledTools = ["recall", "remember"]
        let restricted = automatic.restricted(by: current)
        precondition(restricted.access == .ask)
        precondition(current.restricted(by: automatic).disabledTools == current.disabledTools)
        precondition(automatic.restricted(by: nil).permittedTools.isEmpty)
        precondition(Agent().restricted(by: automatic).permittedTools.isEmpty)
        func call(_ name: String, _ args: [String: String]) -> ModelReply.Call {
            .init(id: UUID().uuidString, operation: name, input: "", arguments: args)
        }
        var leader = automatic
        leader.teamGrants = ["create_bot", "team_review"]
        let create = call("create_bot", ["title": "Editor", "instructions": "Review drafts"])
        precondition(leader.permits(create))
        precondition(!automatic.restricted(by: leader).permits(create))
        precondition(!leader.restricted(by: automatic).permits(create))
        let plan = Agent(access: .plan)
        for readOnly in [plan.restricted(by: leader), leader.restricted(by: plan)] {
            precondition(readOnly.access == .plan)
            precondition(Set(readOnly.permittedTools.map(\.id)) == ToolSpec.planning)
            precondition(!readOnly.permits(create))
        }
        let alias = call("write_file", ["name": "MEMORY.md", "text": "a"])
        precondition(!restricted.permits(alias))
        precondition(!restricted.permits(call("read_file", ["name": "Memory.md"])))
        precondition(!automatic.permits(call("list_files", ["unexpected": "value"])))
        precondition(restricted.permits(call("read_file", ["name": "source.txt"])))
        let action = RunRecovery.Exchange.Result(id: "first", operation: "remember", input: #"{"text":"a"}"#, output: "Saved")
        let checkpoint = RunRecovery(endpoint: "test", exchanges: [.init(content: "", actions: [action])])
        precondition(checkpoint.canResume(with: automatic))
        precondition(!checkpoint.canResume(with: restricted))
        precondition(RunRecovery(endpoint: "test", chatOnly: true).canResume(with: Agent()))
        do {
            try checkpoint.validate([alias])
            fatalError("Accepted repeated memory write through file alias")
        } catch Provider.Failure.duplicate {}

        var states = [Int: ToolStep.State]()
        let answer = try await Delegation.collect(["first", "fail", "last"], execute: { task in
            if task == "fail" { throw URLError(.timedOut) }
            return task
        }) { index, state, failure in
            states[index] = state
            precondition((failure != nil) == (index == 1))
        }
        precondition(states == [0: .completed, 1: .failed, 2: .completed])
        precondition(answer.failed && answer.text.hasPrefix("Agent 1\nfirst") && answer.text.hasSuffix("Agent 3\nlast"))
        do {
            _ = try await Delegation.collect(["cancel"], execute: { _ in throw CancellationError() }) { _, _, _ in }
            fatalError("Subagent ignored cancellation")
        } catch is CancellationError {}
        print("Tool revocation, memory aliases, partial delegation and child cancellation checks passed")
    }
}
