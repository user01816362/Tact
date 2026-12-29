import SwiftUI

struct FollowUpBar: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @Binding var text: String
    let enabled: Bool
    @State private var showing = false

    var body: some View {
        let items = workspace.data.chats.first { $0.id == id }?.followUps ?? []
        let draft = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let content = !draft.isEmpty || workspace.images[id]?.isEmpty == false
        let eligible = enabled && content && workspace.canQueue(in: id)
            && !draft.hasPrefix("/") && !draft.hasPrefix("@")
        if !items.isEmpty || eligible {
            HStack {
                if let first = items.first {
                    Button {
                        workspace.pauseQueue(id)
                        showing = true
                    } label: {
                        Label {
                            Text(workspace.queueAccess[first.id] == nil ? "Paused queue" : "Queued messages")
                            Text(items.count, format: .number)
                            Text(verbatim: first.text).lineLimit(1).foregroundStyle(.secondary)
                        } icon: { Image(systemName: "text.line.first.and.arrowtriangle.forward") }
                    }
                    .frame(minHeight: 44)
                }
                Spacer()
                if eligible {
                    let chat = workspace.data.chats.first { $0.id == id }
                    if workspace.canReplyAlongside(id), !draft.isEmpty, workspace.images[id]?.isEmpty != false {
                        Button("Send now") {
                            if workspace.replyAlongside(text, in: id) { text = "" }
                        }
                    }
                    if workspace.canSteer(id), workspace.images[id]?.isEmpty != false {
                        Button("Steer") {
                            if workspace.enqueue(text, in: id, steer: true) { text = "" }
                        }
                        .accessibilityHint("Apply after the current tool batch or send as a follow-up.")
                    }
                    let title = workspace.running == id ? String(localized: "Queue")
                        : String(localized: "Queue for \(chat?.agent.name ?? "")")
                    Button(title, systemImage: "text.append") {
                        if workspace.enqueue(text, in: id) { text = "" }
                    }
                    .buttonStyle(.glass)
                }
            }
            .font(.subheadline)
            .padding(.horizontal)
            .sheet(isPresented: $showing) { NavigationStack { FollowUpQueue(id: id) } }
        }
    }
}

struct FollowUpQueue: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var editing: Conversation.FollowUp?

    var body: some View {
        let chat = workspace.data.chats.first { $0.id == id }
        let items = chat?.followUps ?? []
        List {
            if let chat, let first = items.first {
                let provider = workspace.data.provider(for: chat.agent.id)
                Section {
                    ForEach(items) { item in
                        Button { editing = item } label: {
                            VStack(alignment: .leading) {
                                Text(verbatim: item.text).lineLimit(4)
                                if !item.photos.isEmpty {
                                    Label(item.photos.count.formatted(), systemImage: "photo")
                                }
                            }
                        }
                    }
                    .onMove { offsets, destination in
                        workspace.reviseQueue(id) { $0.move(fromOffsets: offsets, toOffset: destination) }
                    }
                    .onDelete { offsets in workspace.reviseQueue(id) { $0.remove(atOffsets: offsets) } }
                } header: {
                    Text(verbatim: chat.agent.name + " · " + provider.model)
                } footer: {
                    Text("Review pauses automatic delivery. Send the first message when ready.")
                }
                Button("Send first message", systemImage: "arrow.up") {
                    if workspace.sendNext(id, confirmed: first.id) { dismiss() }
                }
                .disabled(workspace.running != nil || workspace.data.bot(chat.agent.id)?.paused == true)
            } else {
                Text("Queue is empty")
            }
        }
        .navigationTitle("Queued messages")
        .toolbar { EditButton() }
        .onAppear {
            workspace.editingQueues.insert(id)
            workspace.pauseQueue(id)
        }
        .onDisappear { workspace.editingQueues.remove(id) }
        .sheet(item: $editing) { item in
            NavigationStack { FollowUpEditor(id: id, item: item) }
        }
    }
}

private struct FollowUpEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State var item: Conversation.FollowUp

    var body: some View {
        let draft = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
        Form {
            TextField("Message", text: $item.text, axis: .vertical)
            Button("Save") {
                workspace.reviseQueue(id) { items in
                    if let index = items.firstIndex(where: { $0.id == item.id }) { items[index].text = draft }
                }
                dismiss()
            }
            .disabled((draft.isEmpty && item.photos.isEmpty) || draft.utf8.count > 65536
                      || draft.hasPrefix("/") || draft.hasPrefix("@"))
        }
        .navigationTitle("Edit message")
    }
}
