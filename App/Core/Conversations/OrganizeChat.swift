import Foundation

extension Workspace {
    func organize(_ id: UUID, update: (inout Conversation) -> Void) {
        guard let index = data.chats.firstIndex(where: { $0.id == id && !$0.isChannel }) else { return }
        let previous = data.chats[index]
        update(&data.chats[index])
        if !save() { data.chats[index] = previous }
    }
}

extension Workspace {
    func updateFolder(_ folder: String, to name: String?, within ids: Set<UUID>) -> Bool {
        let previous = data.chats
        ChatFolders.update(&data.chats, within: ids, folder: folder, to: name)
        if save() { return true }
        data.chats = previous
        return false
    }
}
