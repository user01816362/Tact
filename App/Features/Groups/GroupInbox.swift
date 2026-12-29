import SwiftUI

struct GroupInbox: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID

    var body: some View {
        let rooms = workspace.data.rooms ?? []
        let items = rooms.first(where: { $0.id == id })?.deliveries ?? []
        List {
            ForEach(items.reversed()) { item in
                if let source = rooms.first(where: { $0.id == item.source }),
                   let original = source.messages.first(where: { $0.id == item.message }) {
                    Section {
                        Text(verbatim: original.body).textSelection(.enabled)
                        DisclosureGroup("Delivery details") {
                            DeliveryReceipt(item: item, destination: id)
                        }
                        if item.pending {
                            Button("Accept into group") { workspace.reviewDelivery(item, in: id, accept: true) }
                            Button("Decline", role: .destructive) { workspace.reviewDelivery(item, in: id, accept: false) }
                        } else if item.declined {
                            Text("Declined")
                        } else {
                            Label("Accepted", systemImage: "checkmark")
                        }
                    } header: {
                        Text(verbatim: source.name + " · " + original.displaySpeaker)
                    } footer: {
                        if item.pending {
                            Text("Accepting shares this message with the group. Reply in chat to start a discussion.")
                        }
                    }
                    .disabled(workspace.running == id)
                }
            }
        }
        .overlay {
            if items.isEmpty { ContentUnavailableView("No incoming messages", systemImage: "tray") }
        }
        .navigationTitle("Group inbox")
    }
}

struct ForwardMenu: View {
    @Environment(Workspace.self) private var workspace
    let source: UUID
    let message: RoomMessage

    var body: some View {
        let rooms = workspace.data.rooms ?? []
        if rooms.count > 1 {
            Menu("Send to group", systemImage: "arrowshape.turn.up.right") {
                ForEach(rooms.filter { $0.id != source }) { target in
                    let sent = target.deliveries?.contains { $0.message == message.id } == true
                    Button(target.name, systemImage: sent ? "checkmark" : "tray") {
                        workspace.routeMessage(message.id, from: source, to: target.id)
                    }
                    .disabled(sent || workspace.running == target.id)
                }
            }
        }
    }
}
