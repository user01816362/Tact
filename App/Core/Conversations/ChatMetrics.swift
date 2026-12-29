import Foundation

extension Workspace {
    func recordUsage(_ usage: TokenUsage?, in id: UUID, delegated: Bool = false) {
        guard running == id || parallelReplies[id] != nil, let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        var turn = data.chats[i].turns[j]
        turn.requests = (turn.requests ?? 0) + 1
        if let usage { turn.reports = (turn.reports ?? []) + [usage] }
        if !delegated { turn.lastRequest = usage }
        data.chats[i].turns[j] = turn
    }

    func recordDuration(_ started: Date, in id: UUID) {
        guard running == id || parallelReplies[id] != nil, let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        let elapsed = max(0, Date().timeIntervalSince(started))
        data.chats[i].turns[j].duration = (data.chats[i].turns[j].duration ?? 0) + elapsed
    }
}

extension Conversation {
    var reportedUsage: TokenUsage? {
        TokenUsage.sum(turns.filter { $0.copiedFrom == nil }.compactMap(\.usage) + (compactionUsage ?? []))
    }

    func lastContext(for provider: Provider) -> Int? {
        guard let turn = turns.last, turn.status == "Completed", turn.endpoint == provider.endpoint,
              turn.model == provider.model, summary?.at != turn.id else { return nil }
        return turn.lastRequest?.total
    }
}
