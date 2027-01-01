import SwiftUI

struct TeamAssignment: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let room: BotRoom
    @State private var prompt = ""
    @State private var writer: UUID?
    @State private var reviewer: UUID?
    @State private var tools = false

    var body: some View {
        let members = workspace.data.members(of: room).filter { workspace.data.bot($0.id)?.paused == false }
        NavigationStack {
            Form {
                Section {
                    TextField("Task and acceptance criteria", text: $prompt, axis: .vertical).lineLimit(3...10)
                    Picker("Writer", selection: $writer) {
                        Text("Select bot").tag(nil as UUID?)
                        ForEach(members) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                    }
                    .onChange(of: writer) { if writer == reviewer { reviewer = nil } }
                    Picker("Reviewer", selection: $reviewer) {
                        Text("Select bot").tag(nil as UUID?)
                        ForEach(members.filter { $0.id != writer }) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                    }
                } footer: {
                    Text("The reviewer checks the draft and may request one revision. The final decision is yours. All replies are shared with this group.")
                }
                Section {
                    Toggle("Shared tools", isOn: $tools)
                } footer: {
                    Text("Supported models can search this discussion and read shared notes. Private files, plugins and accounts stay separate. Extra model requests may incur charges.")
                }
                Button("Start review") {
                    guard let writer, let reviewer, writer != reviewer else { return }
                    workspace.discuss(roomID: room.id, text: prompt, targets: [writer, reviewer],
                                      replyingTo: nil, retry: nil, rounds: 1, review: true, tools: tools)
                    if workspace.running == room.id { dismiss() }
                }
                .disabled(writer == nil || reviewer == nil || writer == reviewer || workspace.running != nil ||
                          prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || prompt.utf8.count > 8192)
            }
            .navigationTitle("Peer review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

struct TeamReceipt: View {
    @Environment(Workspace.self) private var workspace
    let room: UUID
    let message: RoomMessage
    let open: (UUID) -> Void
    @State private var confirming = false

    var body: some View {
        if let stage = message.stage {
            Label {
                switch stage {
                case .draft: Text("Draft")
                case .review: Text("Peer review")
                case .revision: Text("Revision")
                case .finalReview: Text("Final review")
                }
            } icon: { Image(systemName: stage.reviewing ? "checklist" : "doc.text") }
            .font(.subheadline.weight(.medium))
            if stage.reviewing, message.state == "Completed", let parent = message.parent {
                if message.acceptedDraft == parent {
                    Button("View accepted draft", systemImage: "checkmark.seal") { open(parent) }
                } else if workspace.running != room,
                          workspace.data.rooms?.first(where: { $0.id == room })?.messages.last(where: {
                              $0.task == message.task
                          })?.id == message.id {
                    Button("Accept draft") { confirming = true }
                        .confirmationDialog("Accept the reviewed draft?", isPresented: $confirming, titleVisibility: .visible) {
                            Button("Accept draft") { workspace.acceptDraft(message, roomID: room) }
                        } message: { Text("Records your decision in this group. Nothing is published.") }
                        .disabled(workspace.running != nil)
                }
            }
        }
        if let actions = message.groupActions, !actions.isEmpty {
            DisclosureGroup("Shared tools") {
                ForEach(actions.indices, id: \.self) { index in
                    if actions[index] == "search_discussion" { Text("Searched discussion") }
                    else { Text("Read shared notes") }
                }
            }.font(.subheadline)
        }
    }
}
