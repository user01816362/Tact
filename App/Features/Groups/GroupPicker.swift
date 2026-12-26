import SwiftUI

struct GroupPicker: View {
    @Environment(Workspace.self) private var workspace
    @State private var creating = false
    @State private var members: Set<UUID> = []
    @State private var name = ""

    private var rooms: [BotRoom] { workspace.data.rooms ?? [] }

    var body: some View {
        Section {
            if rooms.isEmpty {
                ContentUnavailableView(
                    "No groups yet",
                    systemImage: "person.3",
                    description: Text("Choose agents to create a shared conversation.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(rooms) { room in
                    NavigationLink {
                        GroupChat(id: room.id)
                    } label: {
                        GroupRow(room: room)
                    }
                }
            }

            Button("Create group", systemImage: "person.2.badge.plus") {
                name = ""
                members.removeAll()
                creating = true
            }
            .disabled(workspace.data.agents.count < 2)
        } header: {
            Text("Groups")
        } footer: {
            if workspace.data.agents.count < 2 {
                Text("Create another agent before starting a group.")
            } else {
                Text("Messages and replies keep their speaker, order, and parent message.")
            }
        }
        .sheet(isPresented: $creating) {
            NavigationStack {
                Form {
                    Section("Group") {
                        TextField("Name", text: $name)
                    }
                    Section("Agents · choose 2 to 6") {
                        ForEach(workspace.data.agents) { agent in
                            Toggle(agent.name, isOn: Binding(
                                get: { members.contains(agent.id) },
                                set: { enabled in
                                    if enabled { members.insert(agent.id) }
                                    else { members.remove(agent.id) }
                                }
                            ))
                        }
                    }
                }
                .navigationTitle("New group")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { creating = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create") {
                            let ids = workspace.data.agents.map(\.id).filter { members.contains($0) }
                            let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            workspace.data.rooms = rooms + [BotRoom(name: cleanName, members: ids)]
                            workspace.save()
                            creating = false
                        }
                        .disabled(!(2...6).contains(members.count)
                                  || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
    }
}

private struct GroupRow: View {
    let room: BotRoom

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(room.name)
                .font(.headline)
            if let last = room.messages.last {
                Text("\(last.speaker) · \(last.body)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else {
                Text("\(room.members.count) agents")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
