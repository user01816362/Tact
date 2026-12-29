import SwiftUI

struct GroupPicker: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var setup: GroupSetup
    let saved: (UUID) -> Void
    @State private var creating = false
    @State private var query = ""
    @State private var confirm = false
    @State private var error: String?

    private var roster: [Agent] {
        let existing = workspace.data.rooms?.first { $0.id == setup.id }?.members ?? []
        return workspace.data.botIdentities.filter { member in
            existing.contains(member.id) || workspace.data.bot(member.id)?.paused == false
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        GroupMark(members: setup.members.compactMap { id in roster.first { $0.id == id } })
                        TextField(setup.valid ? setup.suggestedName(roster) : String(localized: "Group name"), text: $setup.name)
                            .accessibilityLabel("Group name")
                    }
                }
                Section {
                    ForEach(roster.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }) { member in
                        let order = setup.members.firstIndex(of: member.id)
                        MemberChoice(member: member, order: order, paused: workspace.data.bot(member.id)?.paused == true) {
                            setup.toggle(member.id)
                        }
                        .disabled(order == nil && setup.members.count >= 6)
                    }
                    if setup.members.count < 6 {
                        Button("New bot", systemImage: "plus") { creating = true }
                    }
                } header: {
                    Text("Members · \(setup.members.count) of 6")
                } footer: {
                    Text("Select 2 to 6 bots in reply order. Leave the name blank to use their names.")
                }
                if setup.members.count >= 2 {
                    Section {
                        Picker("Group leader", selection: $setup.leader) {
                            Text("None").tag(nil as UUID?)
                            ForEach(roster.filter { setup.members.contains($0.id) }) { member in
                                Text(verbatim: member.name).tag(Optional(member.id))
                            }
                        }
                    } footer: {
                        Text("The leader is selected first when you reply to an accepted message. You can change recipients before sending.")
                    }
                }
                if let error { Text(DisplayText.label(error)).foregroundStyle(.red) }
            }
            .onAppear {
                setup.members.removeAll { workspace.data.bot($0) == nil }
            }
            .searchable(text: $query, prompt: "Find a bot")
            .navigationTitle(setup.id == nil ? String(localized: "New group") : String(localized: "Edit group"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(setup.id == nil ? String(localized: "Create") : String(localized: "Save")) {
                        if let room = workspace.data.rooms?.first(where: { $0.id == setup.id }),
                           !room.messages.isEmpty, !Set(setup.members).isSubset(of: room.members) {
                            confirm = true
                        } else { save() }
                    }
                    .disabled(!setup.valid || (setup.id != nil && workspace.running == setup.id))
                    .confirmationDialog("Share earlier messages?", isPresented: $confirm, titleVisibility: .visible) {
                        Button("Add members and save", action: save)
                    } message: {
                        Text("When new members reply, their models can receive earlier messages from this group.")
                    }
                }
            }
            .sheet(isPresented: $creating) {
                BotEditor(bot: ChatBot(), created: { id in
                    setup.toggle(id)
                    query = ""
                })
            }
        }
    }

    private func save() {
        guard let id = workspace.saveGroup(setup) else {
            error = workspace.issue ?? "Couldn’t save this group."
            return
        }
        dismiss()
        saved(id)
    }
}
