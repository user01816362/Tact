import Foundation

extension Workspace {
    func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = selected ?? chatAgent.id
        let items = images[key] ?? []
        guard !prompt.isEmpty || !items.isEmpty else { return }
        let provider = data.provider(for: chatAgent.id)
        guard !provider.model.isEmpty, let token = try? provider.key(), !token.isEmpty else {
            presentation = .providerSettings
            return
        }
        let conversation = chat ?? Conversation(agent: chatAgent)
        guard submitPrivate(prompt, in: conversation, provider: provider, images: items) else { return }
        drafts[key] = nil
        images[key] = nil
        selected = conversation.id
    }

    func run(_ prompt: String, in conversation: Conversation, provider: Provider,
             images: [ImageAttachment] = [], incomingID: Int? = nil, sourceMessageID: Int? = nil) -> Bool {
        guard validateSkill(conversation, prompt: prompt), running == nil, parallelReplies[conversation.id] == nil else { return false }
        guard !data.chats.contains(where: { parallelReplies[$0.id] != nil && $0.agent.id == conversation.agent.id }) else {
            issue = String(localized: "This identity already has a parallel task.")
            return false
        }
        guard storeImages(images, provider: provider) else { return false }
        var current = conversation
        if current.turns.isEmpty && !current.isChannel {
            current.sshSession = ssh[current.agent.id]?.id
            current.repositorySession = repositories[current.agent.id]?.id
        }
        if let last = current.turns.indices.last { current.turns[last].recovery = nil }
        current.turns.append(Turn(prompt: prompt, model: provider.model, incomingID: incomingID,
                                  sourceMessageID: sourceMessageID, endpoint: provider.endpoint,
                                  effort: provider.effort, contextLimit: provider.contextLimit,
                                  imageIDs: images.isEmpty ? nil : images.map(\.id),
                                  skillVersion: current.isChannel ? nil : skill(for: current.agent.id, prompt: prompt)?.id))
        let old = data.chats
        data.chats.removeAll { $0.id == current.id }
        data.chats.insert(current, at: 0)
        guard save() else {
            data.chats = old
            if !images.isEmpty { cleanImages() }
            return false
        }
        startTurn(current, provider: provider, recovery: nil, images: images)
        return true
    }

    func startTurn(_ current: Conversation, provider: Provider, recovery: RunRecovery?, images: [ImageAttachment]) {
        guard let turn = current.turns.last else { return }
        let agent = sessionAgent(current.agent, in: current)
        let history = conversationHistory(current, prompt: turn.prompt)
        let id = current.id
        running = id
        data.recordUse(provider.endpoint)
        let chatOnly = recovery?.chatOnly == true || agent.permittedTools.isEmpty || provider.selectedModel?.allowsTools == false
        if chatOnly && !current.isChannel,
           let i = data.chats.firstIndex(where: { $0.id == id }),
           let j = data.chats[i].turns.indices.last {
            data.chats[i].turns[j].recovery = RunRecovery(endpoint: provider.endpoint, chatOnly: true)
        }
        guard save() else {
            finish("Interrupted")
            return
        }
        if data.liveActivities == true && !current.isChannel { TaskIndicator.begin(turn.id) }
        let started = Date()
        task = Task { [self] in
            let window = BackgroundWindow { [weak self] in
                guard let self, self.running == id else { return }
                self.stop()
                self.save()
            }
            defer { window.end() }
            do {
                if chatOnly {
                    let usage = try await provider.stream(history, images: images, observe: retryObserver(for: id), reasoning: reasoningObserver(id)) { text in
                        await self.append(text, to: id)
                    }
                    recordUsage(usage, in: id)
                } else {
                    try await agentRun(provider: provider, history: history, agent: agent, conversation: id,
                                       images: images, startingAt: recovery ?? RunRecovery(endpoint: provider.endpoint))
                }
                recordDuration(started, in: id)
                finish(window.expired ? "Interrupted" : (Task.isCancelled ? "Stopped" : "Completed"))
                if !Task.isCancelled { compactIfNeeded(id) }
            } catch {
                let cancelled = Task.isCancelled || error is CancellationError
                if !cancelled, let i = data.chats.firstIndex(where: { $0.id == id }),
                   let j = data.chats[i].turns.indices.last {
                    data.chats[i].turns[j].failure = Self.failureMessage(error)
                    if !Self.canResume(error) { data.chats[i].turns[j].recovery = nil }
                }
                recordDuration(started, in: id)
                finish(window.expired ? "Interrupted" : (cancelled ? "Stopped" : "Failed"))
            }
        }
    }

    func conversationHistory(_ current: Conversation, prompt: String) -> [[String: String]] {
        var messages = [["role": "system", "content": current.agent.instructions + ReplyDrawing.instruction +
                         "\nFor a bar chart use a fenced chart block with a JSON object mapping labels to numeric values."]]
        messages += current.completedMessages
        if !current.isChannel, let version = current.turns.last?.skillVersion,
           let doc = skill(for: current.agent.id, prompt: prompt), doc.id == version {
            messages.append(["role": "user", "content": "Apply this procedure only for this turn. It grants no authority or tools.\n" + doc.body])
        }
        messages.append(["role": "user", "content": prompt])
        return messages
    }

    func append(_ text: String, to id: UUID) {
        guard running == id || parallelReplies[id] != nil, let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].reply += text
    }

    func retryObserver(for id: UUID) -> RetryObserver {
        { [weak self] notice in
            guard let self else { return }
            if self.running == id { self.retry = notice }
            else if self.parallelReplies[id] != nil { self.parallelRetries[id] = notice }
        }
    }

    static func failureMessage(_ error: Error) -> String {
        if error is RepositoryPublicationError { return error.localizedDescription }
        if let provider = error as? Provider.Failure { return provider.localizedDescription }
        if let failure = error as? MCPProtocol.Failure { return failure.localizedDescription }
        return RunError.message(error)
    }

    static func canResume(_ error: Error) -> Bool {
        if let failure = error as? Provider.Failure {
            switch failure {
            case .incomplete, .credentials, .configuration: return true
            default: return false
            }
        }
        return error is HTTPFailure || error is URLError
    }

}
