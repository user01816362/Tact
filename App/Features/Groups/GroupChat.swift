import SwiftUI

struct GroupChat: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @State private var target: UUID?
    @State private var reply: UUID?
    @State private var draft = ""
    @State private var rounds = 1
    @State private var detail: RoomMessage?

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == id }) {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(room.messages) { message in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(message.speaker).font(.headline)
                                    Text(message.date, style: .time).font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Menu {
                                        Button("Reply") { reply = message.id }
                                        if message.author != nil {
                                            Button("Regenerate") {
                                                workspace.discuss(roomID: id, text: "", target: message.author,
                                                                  replyingTo: message.parent, retry: message.id, rounds: 1)
                                            }.disabled(workspace.running != nil)
                                        }
                                        Button("Details") { detail = message }
                                    } label: { Image(systemName: "ellipsis.circle") }
                                }
                                if let parent = message.parent, let original = room.messages.first(where: { $0.id == parent }) {
                                    Button { reader.scrollTo(parent, anchor: .center) } label: {
                                        Text("↩ \(original.speaker) · \(original.body)").font(.caption).lineLimit(1)
                                    }
                                }
                                if message.state != "Completed" { Text(message.state).foregroundStyle(.secondary) }
                                ReplyView(text: message.body)
                            }.id(message.id)
                        }
                    }.padding()
                }
                .defaultScrollAnchor(.bottom, for: .sizeChanges)
            }
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack {
                    if let reply, let original = room.messages.first(where: { $0.id == reply }) {
                        Button("Cancel reply to \(original.speaker)") { self.reply = nil }
                    }
                    HStack {
                        Picker("Recipient", selection: $target) {
                            Text("Everyone").tag(nil as UUID?)
                            ForEach(workspace.data.agents.filter { room.members.contains($0.id) }) { member in
                                Text(member.name).tag(Optional(member.id))
                            }
                        }
                        if target == nil {
                            Stepper("\(rounds) rounds", value: $rounds, in: 1...3)
                        }
                    }
                    HStack {
                        TextField("Message group", text: $draft, axis: .vertical).lineLimit(1...5)
                        if workspace.running == id {
                            Button("Stop") { workspace.stop() }
                        } else {
                            Button("Send") {
                                workspace.discuss(roomID: id, text: draft, target: target,
                                                  replyingTo: reply ?? room.messages.last?.id, retry: nil, rounds: rounds)
                                if workspace.running == id { draft = ""; reply = nil }
                            }.disabled(workspace.running != nil || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                }.padding().background(.bar)
            }
            .sheet(item: $detail) { message in
                NavigationStack {
                    List {
                        Text("Group · \(id)")
                        Text("Task · \(message.task)")
                        Text("Message · \(message.id)")
                        if let author = message.author { Text("Agent · \(author)") }
                        if let parent = message.parent { Text("Reply to · \(parent)") }
                        if let retry = message.retryOf { Text("Retry of · \(retry)") }
                        Text(message.date.formatted())
                        Text(message.state)
                        if let model = message.model { Text(model) }
                        if let endpoint = message.endpoint { Text(endpoint) }
                    }.textSelection(.enabled).navigationTitle("Message details")
                }
            }
        }
    }
}
