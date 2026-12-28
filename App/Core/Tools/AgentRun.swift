import Foundation

struct ToolReview: Identifiable {
    var id: UUID { step.id }
    let step: ToolStep
    let agentName: String
    let arguments: String
}

extension Workspace {
    func effectiveAgent(_ agent: Agent) -> Agent {
        agent.restricted(by: data.participants.first { $0.id == agent.id })
    }

    func agentRun(provider: Provider, history: [[String: String]], agent: Agent, conversation: UUID,
                  images: [ImageAttachment], startingAt recovery: RunRecovery) async throws {
        let tools = AgentTools(id: agent.id, base: root)
        var state = recovery
        var delegated = state.delegated
        let observe = retryObserver(for: conversation)
        guard state.exchanges.count < 10 else { throw Provider.Failure.limit }
        for _ in state.exchanges.count..<10 {
            try Task.checkCancellation()
            guard provider == data.provider(for: agent.id), data.bot(agent.id)?.paused != true else {
                throw Provider.Failure.changed
            }
            let current = effectiveAgent(agent)
            guard state.canResume(with: current) else { throw Provider.Failure.changed }
            let permitted = current.permittedTools
            let body = try provider.payload(history: history, images: images, recovery: state, tools: permitted,
                                            stream: provider.streamTools ?? true)
            try checkpoint(state, conversation: conversation)
            let response = try await provider.completion(body, observe: observe) { fragment in
                await self.append(fragment, to: conversation)
            }
            try Task.checkCancellation()
            recordUsage(response.usage, in: conversation)
            if response.calls.isEmpty { return }
            try state.validate(response.calls)
            guard response.calls.allSatisfy({ effectiveAgent(agent).permits($0) }) else {
                throw Provider.Failure.changed
            }

            // A crash partway through a batch must not replay an action with unknown outcome.
            try checkpoint(nil, conversation: conversation)
            if !response.content.isEmpty { append("\n\n", to: conversation) }
            var actions: [RunRecovery.Exchange.Result] = []
            for call in response.calls {
                try Task.checkCancellation()
                let live = effectiveAgent(agent)
                guard live.permits(call), data.provider(for: agent.id) == provider else {
                    throw Provider.Failure.changed
                }
                var step = ToolStep(operation: call.operation, filename: call.arguments["name"].map { String($0.prefix(96)) })
                step.remoteTool = live.pluginTitle(for: call.operation)
                let request = ToolReview(step: step, agentName: agent.name, arguments: call.input)
                let output = try await runTool(request, call: call, conversation: conversation,
                                               tools: tools, provider: provider, agent: live,
                                               permitDelegation: !delegated)
                if call.operation == "delegate" { delegated = true }
                actions.append(.init(id: call.id, operation: call.operation, input: call.input, output: output.text))
            }
            state.exchanges.append(.init(content: response.content, actions: actions))
        }
        throw Provider.Failure.limit
    }

    private func checkpoint(_ recovery: RunRecovery?, conversation: UUID) throws {
        guard let i = data.chats.firstIndex(where: { $0.id == conversation }),
              let j = data.chats[i].turns.indices.last, running == conversation else { throw CancellationError() }
        if !data.chats[i].isChannel {
            data.chats[i].turns[j].recovery = recovery
        }
        guard save() else { throw Provider.Failure.storage }
    }

    func decide(_ allow: Bool) {
        review = nil
        presentation = nil
        let pending = decision
        decision = nil
        pending?.resume(returning: allow)
    }
}
