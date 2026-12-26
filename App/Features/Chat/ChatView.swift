import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @State private var history = false

    var body: some View {
        @Bindable var workspace = workspace
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(workspace.chat?.turns ?? []) { turn in
                        Text(turn.prompt)
                            .padding(12)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        if let events = turn.events {
                            DisclosureGroup("Tool activity (\(events.count))") {
                                Text(events.joined(separator: "\n")).font(.caption.monospaced())
                            }
                        }
                        if !turn.reply.isEmpty { ReplyView(text: turn.reply) }
                        if turn.status != "Completed" {
                            HStack {
                                if turn.status == "Running" { ProgressView() }
                                Text(turn.status).foregroundStyle(.secondary)
                                if turn.status != "Running" {
                                    Button("Edit prompt") { workspace.draft = turn.prompt }
                                }
                            }
                        }
                    }
                }
                .textSelection(.enabled)
                .padding()
            }
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .scrollDismissesKeyboard(.interactively)
            .overlay {
                if workspace.chat?.turns.isEmpty ?? true {
                    ContentUnavailableView("New chat", systemImage: "bubble.left", description: Text("Write a message or choose an agent."))
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 6) {
                    HStack(alignment: .bottom) {
                        TextField("Message", text: $workspace.draft, axis: .vertical)
                            .lineLimit(1...6).padding(.vertical, 10)
                        if workspace.running != nil {
                            Button("Stop reply", systemImage: "stop.fill") { workspace.stop() }
                                .buttonStyle(.glassProminent).labelStyle(.iconOnly)
                        } else {
                            Button("Send", systemImage: "arrow.up") { workspace.send() }
                                .buttonStyle(.glassProminent).labelStyle(.iconOnly)
                                .disabled(workspace.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    }
                    .padding(.leading, 16).padding(6)
                    .glassEffect(in: RoundedRectangle(cornerRadius: 26))
                    Button(workspace.data.provider.model) { workspace.settings = true }
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal)
            }
            .navigationTitle(workspace.chat?.agent.name ?? "Tact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("History", systemImage: "clock.arrow.circlepath") { history = true }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") { workspace.settings = true }
                    Button("New chat", systemImage: "square.and.pencil") {
                        workspace.selected = nil
                        workspace.draft = ""
                    }
                }
            }
            .sheet(isPresented: $history) { HistoryView() }
        }
    }
}

struct HistoryView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List(workspace.data.chats.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }) { chat in
                Button(chat.title) {
                    workspace.selected = chat.id
                    workspace.draft = ""
                    dismiss()
                }
                .swipeActions {
                    if workspace.running != chat.id {
                        Button("Delete", role: .destructive) {
                            workspace.data.chats.removeAll { $0.id == chat.id }
                            workspace.save()
                        }
                    }
                }
            }
            .searchable(text: $search)
            .navigationTitle("History")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
