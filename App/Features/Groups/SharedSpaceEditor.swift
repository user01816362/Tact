import SwiftUI

struct SharedSpaceEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let room: BotRoom
    @State private var draft: String
    @State private var preview = false
    @State private var failure = false
    @State private var source: UUID?

    init(room: BotRoom) {
        self.room = room
        _draft = State(initialValue: room.space?.current?.text ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Preview", isOn: $preview)
                    if preview {
                        ReplyView(text: draft, storeID: workspace.profile)
                    } else {
                        TextEditor(text: $draft).frame(minHeight: 200)
                    }
                    if !draft.isEmpty { ShareLink(item: draft) }
                } footer: {
                    Text("Saved notes go to the selected bots and their providers with future group requests. The last 12 revisions stay in this group.")
                }
                Section("Add from conversation") {
                    ForEach(room.messages.filter { $0.state == "Completed" && !$0.body.isEmpty }.suffix(20)) { message in
                        Button {
                            draft += (draft.isEmpty ? "" : "\n\n") + message.body
                            source = message.id
                        } label: {
                            VStack(alignment: .leading) {
                                Text(message.displaySpeaker).font(.headline)
                                Text(verbatim: message.body).lineLimit(2)
                            }
                        }
                        .disabled(draft.utf8.count + message.body.utf8.count + 2 > 32768)
                    }
                }
                Section("Revision history") {
                    ForEach((room.space?.revisions ?? []).reversed()) { revision in
                        Button {
                            draft = revision.text
                            source = revision.source
                            preview = true
                        } label: {
                            VStack(alignment: .leading) {
                                Text(revision.date, style: .date)
                                Text(revision.date, style: .time).font(.caption)
                                Text(verbatim: revision.text).lineLimit(2)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Shared space")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(workspace.running == room.id || draft.utf8.count > 32768 ||
                                  draft == (room.space?.current?.text ?? ""))
                }
            }
            .alert("Couldn’t save this revision. Copy your draft and reopen the space.", isPresented: $failure) {
                Button("OK") {}
            }
        }
    }

    private func save() {
        guard workspace.running != room.id,
              let index = workspace.data.rooms?.firstIndex(where: { $0.id == room.id }),
              let live = workspace.data.rooms?[index], live.members == room.members else { failure = true; return }
        var space = live.space ?? SharedSpace()
        guard space.publish(draft, replacing: room.space?.current?.id, source: source) else { failure = true; return }
        workspace.data.rooms?[index].space = space
        guard workspace.save() else {
            workspace.data.rooms?[index] = live
            failure = true
            return
        }
        dismiss()
    }
}
