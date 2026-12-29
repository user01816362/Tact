import Foundation

extension Workspace {
    func canReplyAlongside(_ id: UUID) -> Bool {
        guard canQueue(in: id), running != id, parallelReplies[id] == nil, parallelReplies.count < 2,
              let chat = data.chats.first(where: { $0.id == id }),
              chat.followUps?.isEmpty != false else { return false }
        return sessionAgent(chat.agent, in: chat).permittedTools.isEmpty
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
        let turn = Turn(prompt: prompt, model: provider.model,
                        recovery: RunRecovery(endpoint: provider.endpoint, chatOnly: true),
                        endpoint: provider.endpoint, effort: provider.effort, contextLimit: provider.contextLimit)
        data.chats[index].turns.append(turn)
        guard save() else { data.chats[index].turns.removeLast(); return false }
        let history = conversationHistory(data.chats[index], prompt: prompt)
        parallelReplies[id] = Task {
            let window = BackgroundWindow { [weak self] in
                self?.parallelReplies[id]?.cancel()
                self?.save()
            }
            defer { window.end() }
            let start = Date()
            var failure: String?
            do {
                try Task.checkCancellation()
                guard data.provider(for: owner) == provider else { throw Provider.Failure.changed }
                let usage = try await provider.stream(history) { fragment in
                    await self.append(fragment, to: id)
                }
                try Task.checkCancellation()
                recordUsage(usage, in: id)
            } catch { failure = Self.failureMessage(error) }
            recordDuration(start, in: id)
            parallelReplies[id] = nil
            guard let i = data.chats.firstIndex(where: { $0.id == id && $0.turns.last?.id == turn.id }),
                  let last = data.chats[i].turns.indices.last else { return }
            let status = window.expired ? "Interrupted" : (Task.isCancelled ? "Stopped" : (failure == nil ? "Completed" : "Failed"))
            data.chats[i].turns[last].status = status
            data.chats[i].turns[last].failure = Task.isCancelled ? nil : failure
            if status != "Failed" && status != "Interrupted" { data.chats[i].turns[last].recovery = nil }
            if save() {
                notify("Task " + status.lowercased(), route: ActivityRoute(profile: profile, conversation: id, task: turn.id))
            }
        }
        return true
    }
}
