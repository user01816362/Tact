import Foundation

extension Workspace {
    func discardRecovery(_ id: UUID) {
        guard running == nil,
              let i = data.chats.firstIndex(where: { $0.turns.last?.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].recovery = nil
        save()
    }

    func resume(_ id: UUID) {
        // A dialog can outlive its checkpoint. Only use the current copy in this profile.
        guard running == nil,
              let index = data.chats.firstIndex(where: { $0.turns.last?.id == id && !$0.isChannel }),
              let last = data.chats[index].turns.indices.last else { return }
        let turn = data.chats[index].turns[last]
        guard turn.status == "Failed" || turn.status == "Interrupted", let state = turn.recovery else { return }
        let agent = sessionAgent(data.chats[index].agent, in: data.chats[index])
        guard data.bot(agent.id)?.paused != true else { return }
        guard !data.chats.contains(where: { parallelReplies[$0.id] != nil && $0.agent.id == agent.id }) else { return }
        let provider = data.provider(for: agent.id)
        guard turn.skillVersion == skill(for: agent.id, prompt: turn.prompt)?.id, provider.endpoint == state.endpoint, provider.model == turn.model, provider.effort == turn.effort,
              turn.imageIDs == nil || provider.selectedModel?.allowsImages != false,
              state.canResume(with: agent) else {
            issue = Provider.Failure.changed.localizedDescription
            return
        }
        guard let key = try? provider.key(), !key.isEmpty else {
            presentation = .providerSettings
            return
        }
        guard let images = loadImages(turn) else { return }
        data.chats[index].turns[last].status = "Running"
        data.chats[index].turns[last].failure = nil
        data.chats[index].turns[last].reply = state.prefix
        startTurn(data.chats[index], provider: provider, recovery: state, images: images)
    }
}
