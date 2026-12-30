import SwiftUI

struct ActivityInbox: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        let rooms = (workspace.data.rooms ?? []).filter { $0.deliveries?.contains(where: \.pending) == true }
        if !rooms.isEmpty {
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
        let scheduled = workspace.data.schedules ?? []
        if !scheduled.isEmpty {
            Section("Scheduled messages") {
                ForEach(scheduled.sorted { $0.date < $1.date }) { item in
                    if let owner = workspace.data.identity(for: item.owner),
                       let agent = owner.resolve(in: workspace.data) {
                        NavigationLink {
                            ScheduledPromptsView(owner: owner)
                        } label: {
                            VStack(alignment: .leading) {
                                LabeledContent(agent.name, value: item.date.formatted())
                                if item.blocked { Text("Needs attention").foregroundStyle(.secondary) }
                                else if item.date.timeIntervalSinceNow <= -item.window { Text("Expired").foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            }
        }
    }
}
