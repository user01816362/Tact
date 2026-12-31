import Foundation

extension Workspace {
    func organize(_ id: UUID, update: (inout Conversation) -> Void) {
        guard let index = data.chats.firstIndex(where: { $0.id == id && !$0.isChannel }) else { return }
        let previous = data.chats[index]
        update(&data.chats[index])
        if !save() { data.chats[index] = previous }
    }
}
