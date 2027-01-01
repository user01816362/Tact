import Foundation

extension Workspace {
    func startParallel(_ prompt: String, at index: Int, provider: Provider, scheduled: Bool,
                       images: [ImageAttachment] = []) -> Bool {
        let chat = data.chats[index]
        let owner = chat.agent.id
        let id = chat.id
        guard validateSkill(chat, prompt: prompt), running != id, parallelReplies[id] == nil, parallelCapacity.available,
              !activeSpeakers.contains(owner), !data.chats.contains(where: { $0.agent.id == owner && activeRun($0.id) }),
              !scheduled || images.isEmpty, storeImages(images, provider: provider) else { return false }
        let agent = sessionAgent(chat.agent, in: chat)
        let chatOnly = (scheduled && chat.agent.access != .automatic) || agent.permittedTools.isEmpty || provider.selectedModel?.allowsTools == false
        let initial = RunRecovery(endpoint: provider.endpoint, chatOnly: chatOnly)
        let turn = Turn(prompt: prompt, model: provider.model,
                        recovery: initial,
                        endpoint: provider.endpoint, effort: provider.effort, contextLimit: provider.contextLimit,
                        imageIDs: images.isEmpty ? nil : images.map(\.id),
                        skillVersion: skill(for: owner, prompt: prompt)?.id)
        let previousUse = data.providerUsed
        data.recordUse(provider.endpoint)
        data.chats[index].turns.append(turn)
        guard save() else {
            data.providerUsed = previousUse
            data.chats[index].turns.removeLast()
            if !images.isEmpty { cleanImages() }
            return false
        }
        let live = data.liveActivities == true && !scheduled
        if live { TaskIndicator.begin(turn.id) }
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
                    let usage = try await provider.stream(history, images: images, observe: retryObserver(for: id), reasoning: reasoningObserver(id)) { fragment in
                        await self.append(fragment, to: id)
                    }
                    recordUsage(usage, in: id)
                } else {
                    try await agentRun(provider: provider, history: history, agent: agent, conversation: id,
                                       images: images, startingAt: initial)
                }
                try Task.checkCancellation()
            } catch {
                failure = Self.failureMessage(error)
                recoverable = Self.canResume(error)
            }
            recordDuration(start, in: id)
            reasoningSince[id] = nil
            preparingTools[id] = nil
            parallelRetries[id] = nil
            parallelReplies[id] = nil
            let status = window.expired ? "Interrupted" : (Task.isCancelled ? "Stopped" : (failure == nil ? "Completed" : "Failed"))
            if live { TaskIndicator.finish(turn.id, status: status) }
            guard let i = data.chats.firstIndex(where: { $0.id == id && $0.turns.last?.id == turn.id }),
                  let last = data.chats[i].turns.indices.last else { return }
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
