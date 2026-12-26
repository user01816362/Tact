import Foundation

extension Workspace {
    func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, running == nil else { return }
        let provider = data.provider
        guard let key = try? provider.key(), !key.isEmpty else {
            presentation = .providerSettings
            return
        }
        let conversation = chat ?? Conversation(agent: chatAgent)
        draft = ""
        selected = conversation.id
        run(prompt, in: conversation, provider: provider)
    }

    private func run(_ prompt: String, in conversation: Conversation, provider: Provider) {
        var current = conversation
        var messages = [["role": "system", "content": current.agent.instructions]]
        for turn in current.turns where turn.status == "Completed" {
            messages.append(["role": "user", "content": turn.prompt])
            messages.append(["role": "assistant", "content": turn.reply])
        }
        messages.append(["role": "user", "content": prompt])
        let turn = Turn(prompt: prompt, model: provider.model)
        current.turns.append(turn)
        data.chats.removeAll { $0.id == current.id }
        data.chats.insert(current, at: 0)
        running = current.id
        save()
        let id = current.id
        messages[0]["content"] = current.agent.instructions + "\nFor a bar chart use a fenced chart block with a JSON object mapping labels to numeric values."
        let agent = current.agent
        let history = messages
        task = Task {
            do {
                if (agent.access ?? .off) == .off {
                    try await provider.stream(history) { text in
                        await self.append(text, to: id)
                    }
                } else {
                    let reply = try await agentRun(provider: provider, history: history, agent: agent, conversation: id)
                    append(reply, to: id)
                }
                finish(Task.isCancelled ? "Stopped" : "Completed")
            } catch {
                finish(Task.isCancelled ? "Stopped" : "Failed")
                if !Task.isCancelled { issue = error.localizedDescription }
            }
        }
    }

    private func append(_ text: String, to id: UUID) {
        guard let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].reply += text
    }

    func botReply(_ prompt: String, agent: Agent) async throws -> String {
        guard running == nil, let token = try? data.provider.key(), !token.isEmpty else {
            throw Provider.Failure.configuration
        }
        let conversation = Conversation(bot: true, agent: agent)
        let target = conversation.id
        run(prompt, in: conversation, provider: data.provider)
        let job = task
        await withTaskCancellationHandler {
            await job?.value
        } onCancel: {
            job?.cancel()
            Task { @MainActor in
                if self.running == target { self.stop() }
            }
        }
        guard let result = data.chats.first(where: { $0.id == target })?.turns.last,
              result.status == "Completed" else { throw Provider.Failure.incomplete }
        return result.reply
    }
}
