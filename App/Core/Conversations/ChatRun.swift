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

    func run(_ prompt: String, in conversation: Conversation, provider: Provider, incomingID: Int? = nil) {
        var current = conversation
        if let last = current.turns.indices.last { current.turns[last].recovery = nil }
        current.turns.append(Turn(prompt: prompt, model: provider.model, incomingID: incomingID))
        data.chats.removeAll { $0.id == current.id }
        data.chats.insert(current, at: 0)
        startTurn(current, provider: provider, recovery: nil)
    }

    func startTurn(_ current: Conversation, provider: Provider, recovery: RunRecovery?) {
        guard let turn = current.turns.last else { return }
        let agent = effectiveAgent(current.agent)
        var messages = [["role": "system", "content": agent.instructions +
                         "\nFor a bar chart use a fenced chart block with a JSON object mapping labels to numeric values."]]
        for prior in current.turns.dropLast() where prior.status == "Completed" {
            if current.bot == true && prior.delivery != "Sent" { continue }
            messages.append(["role": "user", "content": prior.prompt])
            messages.append(["role": "assistant", "content": prior.reply])
        }
        messages.append(["role": "user", "content": turn.prompt])
        let history = messages
        let id = current.id
        running = id
        let chatOnly = recovery?.chatOnly == true || agent.permittedTools.isEmpty
        if chatOnly && current.bot != true,
           let i = data.chats.firstIndex(where: { $0.id == id }),
           let j = data.chats[i].turns.indices.last {
            data.chats[i].turns[j].recovery = RunRecovery(endpoint: provider.endpoint, chatOnly: true)
        }
        save()
        task = Task {
            do {
                if chatOnly {
                    try await provider.stream(history, observe: retryObserver(for: id)) { text in
                        await self.append(text, to: id)
                    }
                } else {
                    try await agentRun(provider: provider, history: history, agent: agent, conversation: id,
                                       startingAt: recovery ?? RunRecovery(endpoint: provider.endpoint))
                }
                finish(Task.isCancelled ? "Stopped" : "Completed")
            } catch {
                let cancelled = Task.isCancelled || error is CancellationError
                if !cancelled, let i = data.chats.firstIndex(where: { $0.id == id }),
                   let j = data.chats[i].turns.indices.last {
                    data.chats[i].turns[j].failure = Self.failureMessage(error)
                    if !Self.canResume(error) { data.chats[i].turns[j].recovery = nil }
                }
                finish(cancelled ? "Stopped" : "Failed")
            }
        }
    }

    func append(_ text: String, to id: UUID) {
        guard running == id, let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].reply += text
    }

    func retryObserver(for id: UUID) -> RetryObserver {
        { [weak self] notice in
            guard let self, self.running == id else { return }
            self.retry = notice
        }
    }

    static func failureMessage(_ error: Error) -> String {
        if let provider = error as? Provider.Failure { return provider.localizedDescription }
        return RunError.message(error)
    }

    private static func canResume(_ error: Error) -> Bool {
        if let failure = error as? Provider.Failure {
            switch failure {
            case .incomplete, .credentials, .configuration: return true
            default: return false
            }
        }
        return error is HTTPFailure || error is URLError
    }

}
