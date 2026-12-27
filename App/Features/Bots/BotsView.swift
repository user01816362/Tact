import SwiftUI

struct BotsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var creating = false
    @State private var creatingGroup = false
    @State private var query = ""

    private var matches: [ChatBot] {
        let chats = workspace.data.chats
        var recent = [UUID: Date]()
        for chat in chats where !chat.isChannel {
            if let id = chat.botID, recent[id] == nil { recent[id] = chat.turns.last?.date }
        }
        return (workspace.data.bots ?? []).filter { bot in
            query.isEmpty || bot.identity.name.localizedCaseInsensitiveContains(query) ||
            workspace.data.sessions(for: bot.id).contains { session in
                session.turns.contains { $0.prompt.localizedCaseInsensitiveContains(query)
                    || $0.reply.localizedCaseInsensitiveContains(query) }
            }
        }.sorted { left, right in
            if left.pinned != right.pinned { return left.pinned }
            return (recent[left.id] ?? .distantPast) > (recent[right.id] ?? .distantPast)
        }
    }

    var body: some View {
        @Bindable var workspace = workspace
        NavigationStack(path: $workspace.botPath) {
            let bots = matches
            let rooms = (workspace.data.rooms ?? []).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
            let channels = workspace.data.chats.filter { $0.isChannel }
            List {
                ForEach(bots) { bot in
                    BotInboxRow(bot: bot) {
                        workspace.botPath.append(.chat(bot.id, session: workspace.data.sessions(for: bot.id).first?.id))
                    }
                }
                if !rooms.isEmpty {
                    Section("Groups") {
                        ForEach(rooms) { room in
                            NavigationLink(value: BotDestination.group(room.id)) { GroupRow(room: room) }
                        }
                    }
                }
                if !channels.isEmpty && query.isEmpty {
                    Section {
                        NavigationLink {
                            ChannelHistory(chats: channels)
                        } label: {
                            Label("Channel history", systemImage: "tray")
                        }
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if bots.isEmpty && rooms.isEmpty {
                    if !query.isEmpty { ContentUnavailableView.search(text: query) }
                    else if channels.isEmpty {
                        ContentUnavailableView {
                            Label("No bots yet", systemImage: "text.bubble")
                        } description: {
                            Text("Create a bot with its own instructions, tools and memory.")
                        } actions: {
                            Button("New bot", systemImage: "plus") { creating = true }.buttonStyle(.glassProminent)
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Bots, groups and messages")
            .navigationTitle("Bots")
            .toolbar {
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Menu("New", systemImage: "plus") {
                        Button("New bot", systemImage: "text.bubble") { creating = true }
                        Button("New group", systemImage: "person.2") { creatingGroup = true }
                    }
                }
            }
            .navigationDestination(for: BotDestination.self) { destination in
                switch destination {
                case .chat(let id, let session): BotChat(id: id, session: session)
                case .group(let id): GroupChat(id: id)
                }
            }
            .sheet(isPresented: $creating) {
                BotEditor(bot: ChatBot(), created: { workspace.botPath.append(.chat($0, session: nil)) })
            }
            .sheet(isPresented: $creatingGroup) {
                GroupPicker { workspace.botPath.append(.group($0)) }
            }
        }
    }
}
