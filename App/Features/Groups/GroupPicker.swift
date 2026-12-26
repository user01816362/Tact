import SwiftUI

struct GroupPicker: View {
    @Environment(Workspace.self) private var workspace
    @State private var creating = false
    @State private var members: Set<UUID> = []
    @State private var name = ""

    var body: some View {
        Section("Groups") {
            ForEach(workspace.data.rooms ?? []) { room in
                NavigationLink {
                    GroupChat(id: room.id)
                } label: {
                    VStack(alignment: .leading) {
                        Text(room.name).font(.headline)
                        if let last = room.messages.last {
                            Text("\(last.speaker) · \(last.body)").lineLimit(1).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Button("Create group", systemImage: "person.2.badge.plus") { creating = true }
        }
        .sheet(isPresented: $creating) {
            NavigationStack {
                Form {
                    TextField("Group name", text: $name)
                    Section("Choose 2–6 agents") {
                        ForEach(workspace.data.agents) { agent in
                            Toggle(agent.name, isOn: Binding(get: { members.contains(agent.id) }, set: { enabled in
                                if enabled { members.insert(agent.id) } else { members.remove(agent.id) }
                            }))
                        }
                        if workspace.data.agents.count < 2 { Text("Create another profile in Agents first.") }
                    }
                }
                .navigationTitle("New group")
                .toolbar {
                    Button("Cancel") { creating = false }
                    Button("Create") {
                        let ids = workspace.data.agents.map(\.id).filter { members.contains($0) }
                        workspace.data.rooms = (workspace.data.rooms ?? []) + [BotRoom(name: name, members: ids)]
                        workspace.save()
                        members.removeAll()
                        name = ""
                        creating = false
                    }.disabled(!(2...6).contains(members.count) || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
