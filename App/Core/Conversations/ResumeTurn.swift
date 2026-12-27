import Foundation

extension Workspace {
    func discardRecovery(_ id: UUID) {
        guard running == nil,
              let i = data.chats.firstIndex(where: { $0.turns.last?.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].recovery = nil
        save()
    }

    func resume(_ turn: Turn) {
        guard running == nil, let state = turn.recovery,
              let index = data.chats.firstIndex(where: { $0.turns.last?.id == turn.id && $0.bot != true }),
              let last = data.chats[index].turns.indices.last else { return }
        let provider = data.provider
        guard provider.endpoint == state.endpoint, provider.model == turn.model,
              !effectiveAgent(data.chats[index].agent).permittedTools.isEmpty else {
            issue = Provider.Failure.changed.localizedDescription
            return
        }
        guard let key = try? provider.key(), !key.isEmpty else {
            presentation = .providerSettings
            return
        }
        data.chats[index].turns[last].status = "Running"
        data.chats[index].turns[last].failure = nil
        data.chats[index].turns[last].reply = state.prefix
        startTurn(data.chats[index], provider: provider, recovery: state)
    }
}
