import SwiftUI

struct ReplySelection: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let room: BotRoom
    @State var selection: GroupDraft
    let apply: ([UUID], Int) -> Void

    var body: some View {
        let roster = workspace.data.members(of: room)
        let count = (try? workspace.data.groupSpeakers(room, text: "", targets: selection.targets))?.count ?? 0
        NavigationStack {
            Form {
                Section {
                    Button {
                        selection.targets.removeAll()
                    } label: {
                        HStack {
                            Label("Everyone available", systemImage: "person.2")
                            Spacer()
                            if selection.targets.isEmpty { Image(systemName: "checkmark") }
                        }
                    }
                    ForEach(roster) { member in
                        let paused = workspace.data.bot(member.id)?.paused == true
                        let order = selection.targets.firstIndex(of: member.id)
                        MemberChoice(member: member, order: order, paused: paused) {
                            if let order { selection.targets.remove(at: order) }
                            else { selection.targets.append(member.id) }
                        }
                        .disabled(paused && order == nil)
                    }
                } footer: {
                    Text("Tap bots in reply order. All members share the group history. Use Everyone to let @mentions choose who replies.")
                }
                if count > 1 {
                    Section {
                        Picker("Rounds", selection: $selection.rounds) {
                            ForEach(1...3, id: \.self) { number in Text("\(number)").tag(number) }
                        }
                        .pickerStyle(.segmented)
                    } header: {
                        Text("Rounds")
                    } footer: {
                        Text("Up to \(count * selection.rounds) replies. Each bot sees the previous reply.")
                    }
                }
            }
            .navigationTitle("Who replies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        apply(selection.targets, GroupRecipients.rounds(selection.rounds, count: count))
                        dismiss()
                    }.disabled(count == 0 && !selection.targets.isEmpty)
                }
            }
        }
    }
}
