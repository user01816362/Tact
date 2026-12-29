import Foundation

extension Workspace {
    @discardableResult
    func routeMessage(_ message: UUID, from source: UUID, to target: UUID) -> Bool {
        guard let origin = data.rooms?.first(where: { $0.id == source }),
              let original = origin.messages.first(where: { $0.id == message }) else { return false }
        return updateMailbox(target) { $0.receive(original, from: source) }
    }

    func reviewDelivery(_ item: GroupDelivery, in target: UUID, accept: Bool) {
        guard let source = data.rooms?.first(where: { $0.id == item.source }) else { return }
        if updateMailbox(target, change: { $0.resolve(item.id, from: source, accept: accept) }), accept {
            publishSnapshot()
        }
    }

    private func updateMailbox(_ target: UUID, change: (inout BotRoom) -> Bool) -> Bool {
        guard running != target, let index = data.rooms?.firstIndex(where: { $0.id == target }),
              let previous = data.rooms?[index] else { return false }
        var updated = previous
        guard change(&updated) else { return false }
        data.rooms?[index] = updated
        guard save() else { data.rooms?[index] = previous; return false }
        return true
    }
}
