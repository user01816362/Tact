import Foundation

extension Workspace {
    var parallelCapacity: ParallelCapacity {
        ParallelCapacity(preference: data.parallelLimit, running: parallelReplies.count)
    }

    func canSendAlongside(owner: UUID, conversation: UUID?) -> Bool {
        guard running != nil, compacting == nil, parallelCapacity.available,
              data.bot(owner)?.paused != true, canSelectModel(for: owner) else { return false }
        guard let conversation else { return true }
        guard let chat = data.chats.first(where: { $0.id == conversation }),
              data.identity(for: owner)?.owns(chat) == true else { return false }
        return chat.acceptsParallelReply
    }

    // Only a deliberate composer submission can start a second private conversation.
    func submitPrivate(_ prompt: String, in chat: Conversation, provider: Provider,
                       images: [ImageAttachment]) -> Bool {
        if running == nil { return run(prompt, in: chat, provider: provider, images: images) }
        let owner = chat.agent.id
        let index = data.chats.firstIndex { $0.id == chat.id }
        guard !prompt.isEmpty || !images.isEmpty, data.identity(for: owner)?.owns(chat) == true,
              canSendAlongside(owner: owner, conversation: index == nil ? nil : chat.id) else { return false }
        if let index {
            return startParallel(prompt, at: index, provider: provider, scheduled: false, images: images)
        }
        guard chat.turns.isEmpty else { return false }
        var fresh = chat
        fresh.sshSession = ssh[owner]?.id
        fresh.repositorySession = repositories[owner]?.id
        data.chats.insert(fresh, at: 0)
        guard startParallel(prompt, at: 0, provider: provider, scheduled: false, images: images) else {
            data.chats.removeFirst()
            return false
        }
        return true
    }
}
