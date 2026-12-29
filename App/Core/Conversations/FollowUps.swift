import Foundation

struct QueueAuthorization {
    let order: UInt64
    let agent: Agent
    let provider: Provider
    let ssh: UUID?
    let repository: UUID?
}

extension Workspace {
    func canQueue(in id: UUID) -> Bool {
        guard let running, compacting == nil, parallelReplies[id] == nil,
              let chat = data.chats.first(where: { $0.id == id && !$0.isChannel }),
              let owner = data.identity(for: chat.agent.id), owner.owns(chat),
              data.bot(owner.id)?.paused != true, let turn = chat.turns.last else { return false }
        return running == id ? turn.status == "Running" : turn.status == "Completed"
    }

    func advanceQueues(after status: String, saved: Bool) {
        guard saved, status == "Completed" else {
            queueAccess.removeAll()
            return
        }
        let candidates = data.chats.compactMap { chat -> (UUID, UInt64)? in
            guard let first = chat.followUps?.first, let access = queueAccess[first.id] else { return nil }
            return (chat.id, access.order)
        }
        for (id, _) in candidates.sorted(by: { $0.1 < $1.1 }) {
            guard data.chats.first(where: { $0.id == id })?.turns.last?.status == "Completed"
            else { pauseQueue(id); continue }
            if sendNext(id) { break }
            pauseQueue(id)
        }
    }

    func enqueue(_ text: String, in id: UUID, steer: Bool = false) -> Bool {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let photos = images[id] ?? []
        guard !steer || (canSteer(id) && photos.isEmpty), canQueue(in: id),
              let index = data.chats.firstIndex(where: { $0.id == id && !$0.isChannel }),
              !prompt.isEmpty || !photos.isEmpty, !prompt.hasPrefix("/"), !prompt.hasPrefix("@") else { return false }
        let chat = data.chats[index]
        let provider = data.provider(for: chat.agent.id)
        let agent = effectiveAgent(chat.agent)
        guard (chat.followUps?.count ?? 0) < 20, prompt.utf8.count <= 65536 else {
            issue = String(localized: "Queue limit reached. Use up to 20 messages and 64 KB per message.")
            return false
        }
        guard storeImages(photos, provider: provider) else { return false }
        let item = Conversation.FollowUp(text: prompt, photos: photos.map(\.id), steerTurn: steer ? chat.turns.last?.id : nil)
        data.chats[index].followUps = (chat.followUps ?? []) + [item]
        guard save() else {
            data.chats[index] = chat
            cleanImages()
            return false
        }
        let canContinue = (chat.followUps ?? []).allSatisfy { queueAccess[$0.id] != nil }
        if canContinue && !editingQueues.contains(id) {
            queueAccess[item.id] = QueueAuthorization(order: DispatchTime.now().uptimeNanoseconds, agent: agent, provider: provider,
                ssh: ssh[agent.id]?.id, repository: repositories[agent.id]?.id)
        }
        images[id] = nil
        return true
    }

    func pauseQueue(_ id: UUID) {
        for item in data.chats.first(where: { $0.id == id })?.followUps ?? [] {
            queueAccess[item.id] = nil
        }
    }

    func reviseQueue(_ id: UUID, change: (inout [Conversation.FollowUp]) -> Void) {
        guard let i = data.chats.firstIndex(where: { $0.id == id }),
              var items = data.chats[i].followUps else { return }
        let old = items
        change(&items)
        pauseQueue(id)
        data.chats[i].followUps = items.isEmpty ? nil : items
        if !save() { data.chats[i].followUps = old }
        else if items.count < old.count { cleanImages() }
    }

    // Removing the head and appending its turn share one atomic archive write in run().
    @discardableResult
    func sendNext(_ id: UUID, confirmed: UUID? = nil) -> Bool {
        guard running == nil, var chat = data.chats.first(where: { $0.id == id }),
              let item = chat.followUps?.first, let owner = data.identity(for: chat.agent.id),
              owner.owns(chat), data.bot(owner.id)?.paused != true else { return false }
        let provider = data.provider(for: owner.id)
        if let confirmed {
            guard confirmed == item.id else { return false }
        } else {
            guard let access = queueAccess[item.id], access.agent == effectiveAgent(chat.agent),
                  access.provider == provider, access.ssh == ssh[owner.id]?.id,
                  access.repository == repositories[owner.id]?.id else { pauseQueue(id); return false }
        }
        guard !provider.model.isEmpty, let key = try? provider.key(), !key.isEmpty,
              let photos = loadPhotos(item.photos) else {
            pauseQueue(id)
            issue = String(localized: "Check the provider and attachments before sending.")
            return false
        }
        chat.followUps?.removeFirst()
        if chat.followUps?.isEmpty == true { chat.followUps = nil }
        guard run(item.text, in: chat, provider: provider, images: photos) else { pauseQueue(id); return false }
        queueAccess[item.id] = nil
        return true
    }
}
