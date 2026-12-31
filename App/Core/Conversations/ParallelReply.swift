import Foundation

extension Workspace {
    func canReplyAlongside(_ id: UUID) -> Bool {
        guard canQueue(in: id), running != id, parallelReplies[id] == nil, parallelReplies.count < 2,
              let chat = data.chats.first(where: { $0.id == id }),
              chat.followUps?.isEmpty != false else { return false }
        return !data.chats.contains { activeRun($0.id) && $0.agent.id == chat.agent.id }
            && !activeSpeakers.contains(chat.agent.id)
    }

    func replyAlongside(_ text: String, in id: UUID) -> Bool {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canReplyAlongside(id), !prompt.isEmpty, images[id]?.isEmpty != false,
              let index = data.chats.firstIndex(where: { $0.id == id }) else { return false }
        let owner = data.chats[index].agent.id
        let provider = data.provider(for: owner)
        guard !provider.model.isEmpty, let token = try? provider.key(), !token.isEmpty else {
            presentation = .providerSettings
            return false
        }
        return startParallel(prompt, at: index, provider: provider, scheduled: false)
    }

    func startParallel(_ prompt: String, at index: Int, provider: Provider, scheduled: Bool) -> Bool {
        let chat = data.chats[index]
        let owner = chat.agent.id
        let id = chat.id
        guard running != id, parallelReplies[id] == nil, parallelReplies.count < 2 else { return false }
        let agent = sessionAgent(chat.agent, in: chat)
        let chatOnly = scheduled || agent.permittedTools.isEmpty || provider.selectedModel?.allowsTools == false
        let initial = RunRecovery(endpoint: provider.endpoint, chatOnly: chatOnly)
        let turn = Turn(prompt: prompt, model: provider.model,
                        recovery: initial,
                        endpoint: provider.endpoint, effort: provider.effort, contextLimit: provider.contextLimit)
        let previousUse = data.providerUsed
        data.recordUse(provider.endpoint)
        data.chats[index].turns.append(turn)
        guard save() else {
            data.providerUsed = previousUse
            data.chats[index].turns.removeLast()
            return false
        }
        let history = conversationHistory(data.chats[index], prompt: prompt)
        parallelReplies[id] = Task { [self] in
            let window = BackgroundWindow { [weak self] in
                self?.parallelReplies[id]?.cancel()
                self?.save()
            }
            defer { window.end() }
            let start = Date()
            var failure: String?
            var recoverable = false
            do {
                try Task.checkCancellation()
                guard data.provider(for: owner) == provider else { throw Provider.Failure.changed }
                if chatOnly {
                    let usage = try await provider.stream(history, observe: retryObserver(for: id)) { fragment in
                        await self.append(fragment, to: id)
                    }
                    recordUsage(usage, in: id)
                } else {
                    try await agentRun(provider: provider, history: history, agent: agent, conversation: id,
                                       images: [], startingAt: initial)
                }
                try Task.checkCancellation()
            } catch {
                failure = Self.failureMessage(error)
                recoverable = Self.canResume(error)
            }
            recordDuration(start, in: id)
            preparingTools[id] = nil
            parallelRetries[id] = nil
            parallelReplies[id] = nil
            guard let i = data.chats.firstIndex(where: { $0.id == id && $0.turns.last?.id == turn.id }),
                  let last = data.chats[i].turns.indices.last else { return }
            let status = window.expired ? "Interrupted" : (Task.isCancelled ? "Stopped" : (failure == nil ? "Completed" : "Failed"))
            data.chats[i].turns[last].status = status
            data.chats[i].turns[last].failure = Task.isCancelled ? nil : failure
            if status != "Interrupted" && !(status == "Failed" && recoverable) { data.chats[i].turns[last].recovery = nil }
            if save() {
                if status == "Completed" { compactIfNeeded(id) }
                recordWork(in: id, status: status)
                notify("Task " + status.lowercased(), route: ActivityRoute(profile: profile, conversation: id, task: turn.id))
            }
        }
        return true
    }
}
