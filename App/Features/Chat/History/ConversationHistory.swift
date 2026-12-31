import SwiftUI

struct ConversationHistory: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let chats: [Conversation]
    let open: (UUID) -> Void
    let removed: (UUID) -> Void
    @State private var search = ""
    @State private var filter = ChatFilter.all
    @State private var filing: UUID?
    @State private var name = ""

    private var folders: [String] {
        Set(chats.compactMap(\.folder)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func matches(_ chat: Conversation) -> Bool {
        guard filter.includes(chat) else { return false }
        return search.isEmpty || chat.agent.name.localizedCaseInsensitiveContains(search)
            || chat.folder?.localizedCaseInsensitiveContains(search) == true
            || workspace.drafts[chat.id]?.localizedCaseInsensitiveContains(search) == true
            || chat.turns.contains { $0.prompt.localizedCaseInsensitiveContains(search) ||
                $0.reply.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        let results = chats.filter { matches($0) }
        let pinned = results.filter { $0.pinned == true }
        let rest = results.filter { $0.pinned != true }
        let names = folders
        NavigationStack {
            List {
                if !pinned.isEmpty {
                    Section("Pinned") { rows(pinned, names: names) }
                }
                if !rest.isEmpty { Section { rows(rest, names: names) } }
            }
            .overlay {
                if results.isEmpty {
                    if !search.isEmpty { ContentUnavailableView.search(text: search) }
                    else if filter != .all {
                        ContentUnavailableView {
                            Label("No matching chats", systemImage: "line.3.horizontal.decrease.circle")
                        } actions: {
                            Button("All chats") { filter = .all }
                        }
                    } else { ContentUnavailableView("No conversations", systemImage: "bubble.left") }
                }
            }
            .searchable(text: $search, prompt: "Search conversations")
            .navigationTitle(filter.title)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Filter chats", systemImage: filter == .all ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill") {
                        Picker("Filter chats", selection: $filter) {
                            Text("All chats").tag(ChatFilter.all)
                            Text("Favorites").tag(ChatFilter.favorites)
                            Text("Unfiled").tag(ChatFilter.unfiled)
                            ForEach(names, id: \.self) { Text($0).tag(ChatFilter.folder($0)) }
                        }
                    }
                }
                if case .folder(let folder) = filter {
                    ToolbarItem(placement: .topBarTrailing) {
                        ChatFolderActions(folder: folder, names: names, chats: chats, filter: $filter)
                            .id(folder)
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .onChange(of: names) {
                if case .folder(let selected) = filter, !names.contains(selected) { filter = .all }
            }
            .alert("New folder", isPresented: Binding(get: { filing != nil }, set: { if !$0 { filing = nil } }), presenting: filing) { id in
                TextField("Folder name", text: $name)
                Button("Cancel", role: .cancel) {}
                Button("Move") {
                    guard let clean = ChatFolders.clean(name) else { return }
                    let target = names.first { $0.localizedCaseInsensitiveCompare(clean) == .orderedSame } ?? clean
                    workspace.organize(id) { $0.folder = target }
                }
                .disabled(ChatFolders.clean(name) == nil)
            }
        }
    }

    @ViewBuilder private func rows(_ items: [Conversation], names: [String]) -> some View {
        ForEach(items) { chat in
            HistoryRow(chat: chat, names: names, open: { open(chat.id); dismiss() },
                       newFolder: { name = ""; filing = chat.id }, removed: { removed(chat.id) })
        }
    }
}
