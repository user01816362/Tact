import SwiftUI

struct ActivityInbox: View {
    @Environment(Workspace.self) private var workspace

    let attention: Bool

    var body: some View {
        let rooms = (workspace.data.rooms ?? []).filter { $0.deliveries?.contains(where: \.pending) == true }
        if attention && !rooms.isEmpty {
            Section("Group inbox") {
                ForEach(rooms) { room in
                    NavigationLink {
                        GroupInbox(id: room.id)
                    } label: {
                        LabeledContent(room.name, value: (room.deliveries?.count(where: \.pending) ?? 0).formatted())
                    }
                }
            }
        }
        let now = Date()
        let scheduled = (workspace.data.schedules ?? []).filter {
            ($0.blocked || ($0.paused != true && !$0.pending(at: now))) == attention
        }
        if !scheduled.isEmpty {
            Section {
                ForEach(scheduled.sorted { $0.date < $1.date }) { item in
                    if let owner = workspace.data.identity(for: item.owner),
                       let agent = owner.resolve(in: workspace.data) {
                        NavigationLink {
                            ScheduledPromptsView(owner: owner)
                        } label: {
                            VStack(alignment: .leading) {
                                LabeledContent(agent.name, value: item.date.formatted())
                                if item.blocked { Text("Needs attention").foregroundStyle(.secondary) }
                                else if item.paused == true { Text("Paused").foregroundStyle(.secondary) }
                                else if !item.pending(at: now) { Text("Expired").foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            } header: {
                if attention { LabeledContent("Review schedules", value: scheduled.count.formatted()) }
                else { LabeledContent("Scheduled messages", value: scheduled.count { $0.pending(at: now) }.formatted()) }
            }
        }
    }
}
