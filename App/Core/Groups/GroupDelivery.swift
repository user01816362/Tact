import Foundation

// The receiving room stores a reference until the user or a permitted group leader accepts the message.
struct GroupDelivery: Codable, Identifiable {
    var id = UUID()
    let source: UUID
    let message: UUID
    var date = Date()
    var accepted: UUID?
    var declined = false
    var forwardedBy: UUID?
    var reviewedBy: UUID?
    var reviewedAt: Date?

    var pending: Bool { accepted == nil && !declined }
}

extension BotRoom {
    mutating func receive(_ message: RoomMessage, from source: UUID, by actor: UUID? = nil) -> Bool {
        guard source != id, message.state == "Completed", !message.body.isEmpty,
              !(deliveries ?? []).contains(where: { $0.source == source && $0.message == message.id }) else {
            return false
        }
        if deliveries == nil { deliveries = [] }
        deliveries?.append(GroupDelivery(source: source, message: message.id, forwardedBy: actor))
        return true
    }

    mutating func resolve(_ id: UUID, from source: BotRoom, accept: Bool, by actor: UUID? = nil) -> Bool {
        guard let index = deliveries?.firstIndex(where: { $0.id == id && $0.pending }),
              let item = deliveries?[index], item.source == source.id else { return false }
        if let actor, actor != leader || !members.contains(actor) { return false }
        guard let original = source.messages.first(where: { $0.id == item.message && $0.state == "Completed" }) else {
            return false
        }
        deliveries?[index].reviewedBy = actor
        deliveries?[index].reviewedAt = Date()
        if !accept {
            deliveries?[index].declined = true
            return true
        }
        let copy = RoomMessage(task: id, author: nil, speaker: source.name + " · " + original.displaySpeaker,
                               parent: nil, retryOf: nil, body: original.body, delivery: id)
        messages.append(copy)
        deliveries?[index].accepted = copy.id
        return true
    }
}
