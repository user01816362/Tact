import SwiftUI

struct BotsView: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @State private var creating = false
    @State private var creatingGroup = false
    @State private var query = ""

    var body: some View {
        @Bindable var workspace = workspace
        NavigationStack(path: $workspace.botPath) {
            let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
            let inbox = BotInbox(bots: workspace.data.bots ?? [], rooms: workspace.data.rooms ?? [],
                                 chats: workspace.data.chats, query: search)
            let channels = workspace.data.chats.filter { $0.isChannel && workspace.data.bot($0.agent.id) != nil }
            List {
                ForEach(inbox.entries) { item in BotInboxRow(item: item) }
                if !inbox.hits.isEmpty {
                    Section("Messages") {
                        ForEach(inbox.hits) { match in
                            NavigationLink(value: match.destination) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(match.name).font(.headline)
                                        Spacer()
                                        Text(match.date, style: .date).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Text(verbatim: match.preview).font(.subheadline)
                                        .foregroundStyle(.secondary).lineLimit(2)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                if !channels.isEmpty && search.isEmpty {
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
                if inbox.entries.isEmpty && inbox.hits.isEmpty {
                    if !search.isEmpty { ContentUnavailableView.search(text: search) }
                    else if channels.isEmpty {
                        ContentUnavailableView {
                            Label("No bots yet", systemImage: "text.bubble")
                        } description: {
                            Text("Chat with one bot or bring several into a group.")
                        } actions: {
                            Button("New bot", systemImage: "plus") { creating = true }.tactPrimaryAction()
                            Button("New group", systemImage: "person.2.badge.plus") { creatingGroup = true }
                        }
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Bots, groups and messages")
            .navigationTitle("Bots")
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .topBarLeading) {
                    Button("New group", systemImage: "person.2.badge.plus") { creatingGroup = true }
                }
                ToolbarItem(placement: profiles.primaryActionPlacement) {
                    Button("New bot", systemImage: "plus") { creating = true }
                }
            }
            .navigationDestination(for: BotDestination.self) { destination in
                switch destination {
                case .chat(let id, let session, let focus): BotChat(id: id, session: session, focus: focus)
                case .group(let id, let focus): GroupChat(id: id, focus: focus)
                }
            }
            .sheet(isPresented: $creating) {
                BotEditor(bot: ChatBot(), created: { workspace.botPath.append(.chat($0, session: nil)) })
            }
            .sheet(isPresented: $creatingGroup) {
                GroupPicker(setup: GroupSetup()) { workspace.botPath.append(.group($0)) }
            }
        }
    }
}
