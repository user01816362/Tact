import Foundation

extension Workspace {
    func runTool(_ request: ToolReview, call: ModelReply.Call, conversation: UUID,
                 tools: AgentTools, provider: Provider, agent: Agent,
                 permitDelegation: Bool) async throws -> ToolOutput {
        var step = request.step
        let answer: ToolDecision
        let arguments = call.arguments
        if !agent.requiresReview(call.operation) {
            answer = .allowOnce
            step.permission = .automatic
        } else {
            guard record(step, conversation: conversation) else { throw Provider.Failure.storage }
            answer = await withCheckedContinuation { continuation in
                notify("Approval needed", approval: request.id)
                decision = continuation
                review = request
                presentation = .toolReview(request)
            }
            step.permission = answer.approved ? .allowed : .denied
        }

        do {
            try Task.checkCancellation()
            guard answer.approved else {
                step.finish(.declined)
                record(step, conversation: conversation)
                return .failure(answer.refusal)
            }
            // The review may have been open while the user edited the profile.
            guard running == conversation, data.provider(for: agent.id) == provider,
                  data.bot(agent.id)?.paused != true, effectiveAgent(agent).permits(call) else {
                throw Provider.Failure.changed
            }
            step.state = .running
            guard record(step, conversation: conversation) else {
                step.state = .waiting
                step.permission = .pending
                throw Provider.Failure.storage
            }
            let output: ToolOutput
            if ToolSpec.publishes.contains(step.operation) {
                guard let repository = repositories[agent.id], repository.publishing,
                      data.chats.contains(where: { $0.id == conversation && $0.repositorySession == repository.id && request.owner.owns($0) })
                else { throw Provider.Failure.changed }
                do { output = .success(try await repository.publish(step.operation, fields: arguments)) }
                catch { throw RepositoryPublicationError() }
            } else if step.operation == "github_diagnostics" {
                guard let repository = repositories[agent.id], let run = Int(arguments["run"] ?? ""), run > 0,
                      data.chats.contains(where: { $0.id == conversation && $0.repositorySession == repository.id && request.owner.owns($0) })
                else { throw Provider.Failure.changed }
                output = .success(try await repository.diagnostics(run: run))
            } else if step.operation == "github_read" {
                guard let repository = repositories[agent.id], step.remoteTool == "GitHub · " + repository.name,
                      data.chats.contains(where: { $0.id == conversation && $0.repositorySession == repository.id && request.owner.owns($0) }),
                      let feed = GitHubRepository.Feed(rawValue: arguments["feed"] ?? "") else {
                    throw Provider.Failure.changed
                }
                let rows = try await repository.load(feed)
                output = .success(rows.isEmpty ? "No results" : rows.joined(separator: "\n"))
            } else if step.operation == "ssh_exec" {
                guard let login = ssh[agent.id], step.remoteTool == "SSH · " + login.label,
                      data.chats.contains(where: { $0.id == conversation && $0.sshSession == login.id && request.owner.owns($0) }) else {
                    throw Provider.Failure.changed
                }
                let response = try await SSHCommand.run(arguments["command"] ?? "", login: login)
                output = ToolOutput(text: "Exit status \(response.status)\n" + response.output, failed: response.status != 0)
            } else if step.operation == "browser_open" {
                output = try await openPage(arguments["url"] ?? "", for: request.owner, agent: agent, conversation: conversation)
            } else if step.operation == "browser_read" {
                output = try await readPage(arguments["url"] ?? "", owner: request.owner, in: conversation, agent: agent)
            } else if step.operation.hasPrefix("image_") {
                output = try await imageTool(call, owner: request.owner)
            } else if ToolSpec.team.contains(where: { $0.id == step.operation }) {
                output = teamTool(call, owner: request.owner, conversation: conversation)
            } else if step.operation.hasPrefix("mcp_") {
                output = try await runPlugin(call: call, agent: agent)
            } else if step.operation == "delegate_research" {
                guard permitDelegation else { throw Provider.Failure.limit }
                output = try await researchAssignment(arguments["task"] ?? "", owner: request.owner,
                    chat: conversation, agent: agent, provider: provider, tools: tools)
            } else if step.operation == "delegate" {
                let tasks = (arguments["tasks"] ?? "").components(separatedBy: "\n---\n").filter { !$0.isEmpty }
                if permitDelegation, (1...3).contains(tasks.count) {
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
                    output = .failure("One delegation per turn, with one to three assignments.")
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
