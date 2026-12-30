import Foundation

extension Workspace {
    // An action must have a durable running record before handing control to another system.
    @discardableResult
    func record(_ step: ToolStep, conversation: UUID) -> Bool {
        guard activeRun(conversation), let i = data.chats.firstIndex(where: { $0.id == conversation }),
              let j = data.chats[i].turns.indices.last else { return false }
        var steps = data.chats[i].turns[j].steps ?? []
        if let index = steps.firstIndex(where: { $0.id == step.id }) {
            steps[index] = step
        } else {
            steps.append(step)
        }
        data.chats[i].turns[j].steps = steps
        return save()
    }

    func sessionAgent(_ agent: Agent, in chat: Conversation) -> Agent {
        var current = effectiveAgent(agent)
        if chat.sshSession == nil || chat.sshSession != ssh[agent.id]?.id {
            current.extraGrants?.remove("ssh_exec")
        }
        let repository = repositories[agent.id]
        let connected = repository != nil && chat.repositorySession == repository?.id
        if !connected { current.extraGrants?.subtract(["github_read", "github_diagnostics", "github_file", "github_compare"]) }
        if !connected || repository?.merging != true { current.extraGrants?.remove("github_merge") }
        if !connected || repository?.fileUpdates != true {
            current.extraGrants?.remove("github_update_file")
        }
        if !connected || repository?.branchCreation != true {
            current.extraGrants?.remove("github_branch")
        }
        if !connected || repository?.dispatchEnabled != true {
            current.extraGrants?.remove("github_dispatch")
        }
        if !connected || repository?.publishing != true {
            current.extraGrants?.subtract(ToolSpec.publishes)
        }
        return current
    }
}
