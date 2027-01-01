import Foundation

extension Workspace {
    func effectiveAgent(_ agent: Agent) -> Agent {
        agent.restricted(by: data.participants.first { $0.id == agent.id })
    }

    func agentRun(provider: Provider, history: [[String: String]], agent: Agent, conversation: UUID,
                  images: [ImageAttachment], startingAt recovery: RunRecovery) async throws {
        guard let owner = data.identity(for: agent.id),
              let chat = data.chats.first(where: { $0.id == conversation }),
              chat.agent.id == owner.id, chat.isChannel || owner.owns(chat) else { throw Provider.Failure.changed }
        let budget = data.budgets?[owner.id] ?? RunBudget()
        let tools = AgentTools(root: folder(for: owner), budget: budget)
        var state = recovery
        var delegated = state.delegated
        let observe = retryObserver(for: conversation)
        guard state.exchanges.count < budget.roundLimit else { throw Provider.Failure.limit }
        for _ in state.exchanges.count..<budget.roundLimit {
            try Task.checkCancellation()
            guard chat.turns.last?.skillVersion == nil ||
                    skill(for: agent.id, prompt: chat.turns.last?.prompt ?? "")?.id == chat.turns.last?.skillVersion else {
                throw Provider.Failure.changed
            }
            guard provider == data.provider(for: agent.id), data.bot(agent.id)?.paused != true else {
                throw Provider.Failure.changed
            }
            let current = sessionAgent(agent, in: chat)
            guard state.canResume(with: current) else { throw Provider.Failure.changed }
            let permitted = current.permittedTools.filter { spec in
                if budget.childLimit == 0 && ["delegate", "delegate_research"].contains(spec.id) { return false }
                return !chat.isChannel || !ToolSpec.optional.contains(where: { $0.id == spec.id })
            }
            let allowCheckpoint = !state.exchanges.contains { $0.actions.contains { $0.operation == "delegate_research" } }
            let response: ModelReply
            let restored = state.proposal != nil
            if let proposal = state.proposal {
                response = try proposal.reply()
                state.proposal = nil
                append(response.content, to: conversation)
            } else {
                try applySteering(&state, chat: conversation, recoverable: allowCheckpoint)
                let body = try provider.payload(history: history, images: images, recovery: state, tools: permitted,
                                                stream: provider.streamTools ?? true)
                try checkpoint(allowCheckpoint ? state : nil, conversation: conversation)
                response = try await provider.completion(body, observe: observe, reasoning: reasoningObserver(conversation), preparing: { count in
                    await self.updatePreparation(count, in: conversation)
                }) { fragment in
                    await self.append(fragment, to: conversation)
                }
                try Task.checkCancellation()
                preparingTools[conversation] = nil
                recordUsage(response.usage, in: conversation)
            }
            if response.calls.isEmpty { return }
            try state.validate(response.calls)
            guard response.calls.allSatisfy({ call in
                permitted.contains(where: { $0.id == call.operation }) && effectiveAgent(agent).permits(call)
            }) else {
                throw Provider.Failure.changed
            }

            // A crash partway through a batch must not replay an action with unknown outcome.
            let singleReview = allowCheckpoint && !chat.isChannel && response.calls.count == 1 &&
                (restored || chat.turns.last?.skillVersion != nil || effectiveAgent(agent).requiresReview(response.calls[0].operation))
            if singleReview {
                let call = response.calls[0]
                var waiting = state
                waiting.proposal = .init(content: response.content, id: call.id, operation: call.operation, input: call.input)
                try checkpoint(waiting, conversation: conversation)
            } else {
                try checkpoint(nil, conversation: conversation)
            }
            if !response.content.isEmpty { append("\n\n", to: conversation) }
            var actions: [RunRecovery.Exchange.Result] = []
            for call in response.calls {
                try Task.checkCancellation()
                let live = effectiveAgent(agent)
                guard live.permits(call), data.provider(for: agent.id) == provider else {
                    throw Provider.Failure.changed
                }
                var step = ToolStep(operation: call.operation, filename: call.arguments["name"].map { String($0.prefix(384)) })
                step.remoteTool = live.pluginTitle(for: call.operation)
                if call.operation == "ssh_exec", let login = ssh[owner.id] {
                    step.remoteTool = "SSH · " + login.label
                }
                if call.operation.hasPrefix("github_"), let repository = repositories[owner.id] {
                    step.remoteTool = "GitHub · " + repository.name
                }
                let request = ToolReview(owner: owner, step: step, agentName: agent.name, arguments: call.input)
                let output = try await runTool(request, call: call, conversation: conversation,
                                               tools: tools, provider: provider, agent: live,
                                               permitDelegation: !delegated, savedProposal: singleReview)
                if call.operation == "delegate" || call.operation == "delegate_research" { delegated = true }
                actions.append(.init(id: call.id, operation: call.operation, input: call.input, output: output.text))
            }
            state.exchanges.append(.init(content: response.content, actions: actions))
        }
        throw Provider.Failure.limit
    }

    private func updatePreparation(_ count: Int, in conversation: UUID) {
        if activeRun(conversation) { preparingTools[conversation] = count }
    }

    func checkpoint(_ recovery: RunRecovery?, conversation: UUID) throws {
        guard let i = data.chats.firstIndex(where: { $0.id == conversation }),
              let j = data.chats[i].turns.indices.last, activeRun(conversation) else { throw CancellationError() }
        if !data.chats[i].isChannel {
            data.chats[i].turns[j].recovery = recovery
        }
        guard save() else { throw Provider.Failure.storage }
    }
}
