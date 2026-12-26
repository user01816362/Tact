import SwiftUI

struct ChatView: View {
    @Environment(Workspace.self) private var workspace
    @State private var history = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(workspace.chat?.turns ?? []) { turn in
                        Text(turn.prompt)
                            .padding(12)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .contextMenu {
                                Button("Copy", systemImage: "doc.on.doc") { UIPasteboard.general.string = turn.prompt }
                                Button("Edit in new branch", systemImage: "pencil") { workspace.branch(turn, retry: false) }
                                Button("Regenerate in new branch", systemImage: "arrow.clockwise") { workspace.branch(turn, retry: true) }
                                    .disabled(workspace.running != nil)
                            }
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
                    VStack(spacing: 14) {
                        Text(workspace.chat?.agent.name ?? "Tact").font(.largeTitle.bold())
                        Menu("Choose agent", systemImage: "person.2") {
                            ForEach(workspace.data.agents) { agent in
                                Button(agent.name) {
                                    let draft = workspace.draft
                                    workspace.start(agent)
                                    workspace.draft = draft
                                }
                            }
                        }.buttonStyle(.glass)
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { ChatComposer() }
            .navigationTitle(workspace.chat?.agent.name ?? "Tact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("History", systemImage: "clock.arrow.circlepath") { history = true }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Profile and settings", systemImage: "person.crop.circle") { workspace.settings = true }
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

    private var matches: [Conversation] {
        workspace.data.chats.filter { chat in
            chat.bot != true && !chat.turns.isEmpty && (search.isEmpty || chat.agent.name.localizedCaseInsensitiveContains(search)
                || chat.turns.contains { $0.prompt.localizedCaseInsensitiveContains(search) || $0.reply.localizedCaseInsensitiveContains(search) })
        }
    }

    var body: some View {
        NavigationStack {
            List(matches) { chat in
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
