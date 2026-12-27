import SwiftUI

struct GroupPicker: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var members: Set<UUID> = []
    @State private var name = ""
    @State private var creating = false
    let created: (UUID) -> Void

    var body: some View {
        let bots = (workspace.data.bots ?? []).filter { !$0.paused }
        NavigationStack {
            Form {
                Section("Group") { TextField("Name", text: $name) }
                Section("Choose 2 to 6 bots") {
                    ForEach(bots) { bot in
                        Toggle(isOn: Binding(
                            get: { members.contains(bot.id) },
                            set: { enabled in
                                if enabled { members.insert(bot.id) }
                                else { members.remove(bot.id) }
                            }
                        )) {
                            HStack {
                                AgentMark(agent: bot.identity, size: 32)
                                Text(bot.identity.name)
                            }
                        }
                        .disabled(members.count >= 6 && !members.contains(bot.id))
                    }
                    if members.count < 6 {
                        Button("New bot", systemImage: "plus") { creating = true }
                    }
                }
            }
            .navigationTitle("New group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let ids = bots.map(\.id).filter { members.contains($0) }
                        guard (2...6).contains(ids.count) else { return }
                        let room = BotRoom(name: name.trimmingCharacters(in: .whitespacesAndNewlines), members: ids)
                        workspace.data.rooms = (workspace.data.rooms ?? []) + [room]
                        guard workspace.save() else { workspace.data.rooms?.removeLast(); return }
                        dismiss()
                        created(room.id)
                    }
                    .disabled(!(2...6).contains(members.count) || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $creating) {
                BotEditor(bot: ChatBot(), created: { members.insert($0) })
            }
        }
    }
}

struct GroupRow: View {
    let room: BotRoom

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(room.name, systemImage: "person.3")
                .font(.headline)
            if let last = room.messages.last {
                Text("\(last.speaker) · \(last.body)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else {
                Text("\(room.members.count) bots")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
