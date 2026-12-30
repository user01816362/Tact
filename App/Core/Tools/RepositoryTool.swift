import Foundation

extension Workspace {
    func repositoryTool(_ step: inout ToolStep, call: ModelReply.Call, owner: Identity,
                        conversation: UUID, agent: Agent, provider: Provider) async throws -> ToolOutput {
        guard let repository = repositories[agent.id], step.remoteTool == "GitHub · " + repository.name,
              data.chats.contains(where: {
                  $0.id == conversation && $0.repositorySession == repository.id && owner.owns($0)
              }) else { throw Provider.Failure.changed }
        let arguments = call.arguments
        switch step.operation {
        case "github_compare":
            let result = try await repository.compare(base: arguments["base"] ?? "", head: arguments["head"] ?? "")
            try Task.checkCancellation()
            guard repositories[agent.id]?.id == repository.id, effectiveAgent(agent).permits(call),
                  data.provider(for: agent.id) == provider else { throw Provider.Failure.changed }
            return .success(result.summary)
        case "github_merge":
            let sha = try await repository.merge(number: arguments["number"] ?? "", head: arguments["head"] ?? "")
            return .success("Merged " + sha)
        case "github_file":
            let text = try await repository.readFile(arguments)
            try Task.checkCancellation()
            guard repositories[agent.id]?.id == repository.id, effectiveAgent(agent).permits(call),
                  data.provider(for: agent.id) == provider else { throw Provider.Failure.changed }
            return .success(text)
        case "github_update_file":
            let request = try repository.updateFileRequest(arguments)
            try Task.checkCancellation()
            do {
                let response = try await NetworkClient.createdData(request, status: 200)
                struct Receipt: Decodable {
                    struct Commit: Decodable { let sha: String }
                    let commit: Commit
                }
                let sha = try JSONDecoder().decode(Receipt.self, from: response).commit.sha
                guard sha.wholeMatch(of: #/[0-9a-f]{40}/#) != nil else { throw RepositoryPublicationError() }
                return .success("Committed " + sha)
            } catch { throw RepositoryPublicationError() }
        case "github_branch":
            guard let branch = arguments["branch"], let sha = arguments["sha"] else { throw Provider.Failure.changed }
            let request = try repository.createBranchRequest(branch, sha: sha)
            try Task.checkCancellation()
            do {
                let response = try await NetworkClient.createdData(request)
                guard try GitHubRepository.confirmsBranch(response, branch: branch, sha: sha)
                else { throw RepositoryPublicationError() }
                return .success("Created branch " + branch + " at " + sha)
            } catch { throw RepositoryPublicationError() }
        case "github_dispatch":
            guard repository.dispatchEnabled, let path = arguments["workflow"], let ref = arguments["ref"]
            else { throw Provider.Failure.changed }
            let list = try await repository.report(.workflows, as: WorkflowReport.Workflows.self)
            try Task.checkCancellation()
            guard let workflow = list.workflows.first(where: { $0.path == path && $0.state == "active" }),
                  repositories[agent.id]?.id == repository.id, effectiveAgent(agent).permits(call),
                  data.provider(for: agent.id) == provider, data.bot(agent.id)?.paused != true
            else { throw Provider.Failure.changed }
            let run = try await repository.startWorkflow(workflow.id, ref: ref)
            trackWorkflow(run, repository: repository.name, owner: owner.id)
            step.workflowRepository = repository.name
            step.workflowRun = run
            return .success("GitHub accepted workflow run \(run). Completion is pending.")
        case "github_diagnostics":
            guard let run = Int(arguments["run"] ?? ""), run > 0 else { throw Provider.Failure.changed }
            return .success(try await repository.diagnostics(run: run))
        case "github_read":
            guard let feed = GitHubRepository.Feed(rawValue: arguments["feed"] ?? "") else {
                throw Provider.Failure.changed
            }
            let rows = try await repository.load(feed)
            return .success(rows.isEmpty ? "No results" : rows.joined(separator: "\n"))
        default:
            guard ToolSpec.publishes.contains(step.operation), repository.publishing else { throw Provider.Failure.changed }
            do { return .success(try await repository.publish(step.operation, fields: arguments)) }
            catch { throw RepositoryPublicationError() }
        }
    }
}
