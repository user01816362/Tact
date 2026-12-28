import SwiftUI

struct BotSettings: View {
    @Environment(Workspace.self) private var workspace
    @State private var editing = false
    let id: UUID

    var body: some View {
        if let bot = workspace.data.bot(id) {
            List {
                Section {
                    Button { editing = true } label: {
                        HStack(spacing: 12) {
                            AgentMark(agent: bot.identity)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bot.identity.name).font(.headline).foregroundStyle(.primary)
                                Text("Edit bot").font(.subheadline)
                            }
                        }
                    }
                    NavigationLink {
                        ModelPicker(agentID: id)
                    } label: {
                        let model = workspace.data.provider(for: id).model
                        LabeledContent("Model", value: model.isEmpty ? String(localized: "Choose model") : model)
                    }
                    LabeledContent("Tools", value: DisplayText.label(bot.identity.access?.rawValue ?? Access.off.rawValue))
                }
                Section {
                    NavigationLink("Files, memory and browser") {
                        AgentWorkspace(agent: bot.identity, showsConnections: false)
                    }
                    NavigationLink("Plugins") { PluginsView(id: id) }
                    Button(bot.paused ? String(localized: "Resume bot") : String(localized: "Pause bot"), systemImage: bot.paused ? "play" : "pause") {
                        var next = bot
                        next.paused.toggle()
                        workspace.saveBot(next)
                    }
                } footer: {
                    Text("Pausing stops current work involving this bot. Its chats, memory and files stay on this device.")
                }
                Section("Bot ID") {
                    Text(id.uuidString).font(.footnote.monospaced()).textSelection(.enabled)
                }
            }
            .navigationTitle("Bot settings")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editing) { BotEditor(bot: bot) }
        }
    }
}

struct ChannelHistory: View {
    @Environment(Workspace.self) private var workspace
    let chats: [Conversation]

    var body: some View {
        List {
            ForEach(chats) { chat in
                NavigationLink { ChannelTranscript(id: chat.id) } label: { ConversationRow(chat: chat) }
                    .swipeActions(allowsFullSwipe: false) {
                        if workspace.running != chat.id {
                            Button("Delete", systemImage: "trash", role: .destructive) { workspace.removeChat(chat.id) }
                        }
                    }
            }
        }
        .navigationTitle("Channel history")
    }
}
