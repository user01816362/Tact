import SwiftUI

struct DeliveryReceipt: View {
    @Environment(Workspace.self) private var workspace
    let item: GroupDelivery
    let destination: UUID

    var body: some View {
        Group {
            LabeledContent("Delivery", value: item.id.uuidString)
            LabeledContent("Source group", value: item.source.uuidString)
            LabeledContent("Source message", value: item.message.uuidString)
            LabeledContent("Destination", value: destination.uuidString)
            LabeledContent("Forwarded by", value: actor(item.forwardedBy))
            LabeledContent("Sent", value: item.date.formatted())
            if let date = item.reviewedAt {
                LabeledContent("Reviewed by", value: actor(item.reviewedBy))
                LabeledContent("Reviewed", value: date.formatted())
            }
            if let copy = item.accepted {
                LabeledContent("Accepted message", value: copy.uuidString)
            } else if item.declined {
                Text("Declined")
            } else {
                Text("Pending delivery")
            }
        }
        .font(.footnote)
        .textSelection(.enabled)
    }

    private func actor(_ id: UUID?) -> String {
        guard let id else { return String(localized: "You") }
        guard let bot = workspace.data.bot(id) else { return id.uuidString }
        return bot.identity.name + " · " + id.uuidString
    }
}

struct MessageDeliveries: View {
    @Environment(Workspace.self) private var workspace
    let roomID: UUID
    let message: RoomMessage

    var body: some View {
        ForEach(workspace.data.rooms ?? []) { room in
            if let receipt = room.deliveries?.first(where: {
                ($0.message == message.id && $0.source == roomID) ||
                    ($0.id == message.delivery && room.id == roomID)
            }) {
                DisclosureGroup {
                    DeliveryReceipt(item: receipt, destination: room.id)
                } label: {
                    Label(room.name, systemImage: "tray")
                }
            }
        }
    }
}
