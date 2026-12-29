import SwiftUI

struct PrivateAssignment: View {
    @Environment(Workspace.self) private var workspace
    let roomID: UUID
    let message: RoomMessage

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == roomID }) {
            Menu("Draft private assignment", systemImage: "person.crop.circle.badge.plus") {
                ForEach(workspace.data.members(of: room)) { member in
                    Button(member.name) {
                        guard workspace.data.bot(member.id)?.paused == false,
                              let current = workspace.data.rooms?.first(where: { $0.id == roomID }),
                              current.members.contains(member.id),
                              let source = current.messages.first(where: { $0.id == message.id && $0.state == "Completed" })
                        else { return }
                        guard workspace.drafts[member.id] == nil, workspace.images[member.id]?.isEmpty != false else {
                            workspace.issue = String(localized: "This bot already has a draft. Open it in Bots first.")
                            return
                        }
                        let context = String(localized: "Reference from \(current.name) · \(source.displaySpeaker)")
                        workspace.drafts[member.id] = context + "\n" + source.body + "\n\n"
                        workspace.pendingAssignments[member.id] = .init(room: roomID, message: source.id)
                        workspace.botPath.append(.chat(member.id, session: nil))
                    }
                    .disabled(workspace.data.bot(member.id)?.paused != false)
                }
            }
        }
    }
}
