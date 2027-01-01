import Foundation

extension Workspace {
    func runTool(_ request: ToolReview, call: ModelReply.Call, conversation: UUID,
                 tools: AgentTools, provider: Provider, agent: Agent,
                 permitDelegation: Bool, savedProposal: Bool = false) async throws -> ToolOutput {
        var step = request.step
        let answer: ToolDecision
        let arguments = call.arguments
        let skillTurn = data.chats.first { $0.id == conversation }?.turns.last
        if skillTurn?.skillVersion == nil && !savedProposal && !agent.requiresReview(call.operation) {
            answer = .allowOnce
            step.permission = .automatic
        } else {
            guard record(step, conversation: conversation) else { throw Provider.Failure.storage }
            answer = await ask(request, in: conversation)
            step.permission = answer.approved ? .allowed : .denied
        }

        do {
            try Task.checkCancellation()
            // Consume the checkpoint before any approved side effect, even after relaunch.
            if savedProposal { try checkpoint(nil, conversation: conversation) }
            guard answer.approved else {
                step.finish(.declined)
                record(step, conversation: conversation)
                return .failure(answer.refusal)
            }
            // The review may have been open while the user edited the profile.
            let current = effectiveAgent(agent)
            if let version = skillTurn?.skillVersion, skill(for: agent.id, prompt: skillTurn?.prompt ?? "")?.id != version {
                throw Provider.Failure.changed
            }
            guard activeRun(conversation), data.provider(for: agent.id) == provider,
                  data.bot(agent.id)?.paused != true, current.permits(call),
                  step.permission != .automatic || !current.requiresReview(call.operation) else {
                throw Provider.Failure.changed
            }
            step.state = .running
            guard record(step, conversation: conversation) else {
                step.state = .waiting
                step.permission = .pending
                throw Provider.Failure.storage
            }
            let output: ToolOutput
            if step.operation.hasPrefix("github_") {
                output = try await repositoryTool(&step, call: call, owner: request.owner,
                                                  conversation: conversation, agent: agent, provider: provider)
            } else if step.operation == "ssh_exec" {
                guard let login = ssh[agent.id], step.remoteTool == "SSH · " + login.label,
                      data.chats.contains(where: { $0.id == conversation && $0.sshSession == login.id && request.owner.owns($0) }) else {
                    throw Provider.Failure.changed
                }
                let response = try await SSHCommand.run(arguments["command"] ?? "", login: login)
                output = ToolOutput(text: "Exit status \(response.status)\n" + response.output, failed: response.status != 0)
            } else if step.operation == "browser_open" {
                output = try await openPage(arguments["url"] ?? "", for: request.owner, agent: agent, conversation: conversation)
            } else if step.operation == "browser_scroll" {
                output = try await scrollPage(arguments, owner: request.owner, in: conversation, agent: agent)
            } else if step.operation == "browser_search" {
                output = try await fillSearch(arguments, owner: request.owner, chat: conversation, agent: agent)
            } else if step.operation == "browser_links" {
                output = try await pageLinks(arguments["url"] ?? "", owner: request.owner, in: conversation, agent: agent)
            } else if step.operation == "browser_read" {
                output = try await readPage(arguments["url"] ?? "", owner: request.owner, in: conversation, agent: agent)
            } else if step.operation == "guest_console" {
                output = try await guestConsole(call, owner: request.owner, conversation: conversation)
            } else if step.operation.hasPrefix("image_") {
                output = try await imageTool(call, owner: request.owner, conversation: conversation)
            } else if ToolSpec.team.contains(where: { $0.id == step.operation }) {
                output = teamTool(call, owner: request.owner, conversation: conversation)
            } else if step.operation.hasPrefix("mcp_") {
                output = try await runPlugin(call: call, agent: agent)
            } else if step.operation == "delegate_research" {
                guard permitDelegation else { throw Provider.Failure.limit }
                output = try await researchBatch(arguments["task"] ?? "", step: &step, owner: request.owner,
                    chat: conversation, agent: agent, provider: provider, tools: tools)
            } else if step.operation == "delegate" {
                let tasks = (arguments["tasks"] ?? "").components(separatedBy: "\n---\n").filter { !$0.isEmpty }
                if permitDelegation, !tasks.isEmpty, tasks.count <= tools.budget.childLimit {
                    step.children = tasks.map { .init(title: String($0.prefix(100))) }
                    record(step, conversation: conversation)
                    output = try await provider.delegate(tasks, usage: { [weak self] usage in
                        await self?.recordUsage(usage, in: conversation, delegated: true)
                    }) { index, state, failure in
                        step.children?[index].state = state
                        step.children?[index].failure = failure
                        self.record(step, conversation: conversation)
                    }
                } else {
                    output = .failure("One delegation per turn. Check the child assignment limit.")
                }
            } else {
                output = try await tools.execute(step.operation, args: arguments)
                if !output.failed && (step.isMemory || step.operation == "write_file" || step.operation == "create_folder") { filesRevision += 1 }
            }
            step.receivedResult = true
            step.finish(output.failed ? .failed : .completed)
            guard record(step, conversation: conversation) else { throw Provider.Failure.storage }
            return output
        } catch {
            step.finish(Task.isCancelled ? .stopped : .failed)
            record(step, conversation: conversation)
            throw error
        }
    }
}
