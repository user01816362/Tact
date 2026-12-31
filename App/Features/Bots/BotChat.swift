import SwiftUI

struct BotChat: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @State var session: UUID?
    var focus: UUID? = nil
    @State private var history = false
    @State private var creatingGroup = false

    var body: some View {
        if let bot = workspace.data.bot(id) {
            let current = workspace.data.sessions(for: id).first { $0.id == session }
            let key = current?.id ?? id
            let draft = Binding(
                get: { workspace.drafts[key] ?? "" },
                set: { workspace.drafts[key] = $0.isEmpty ? nil : $0 }
            )
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 28) {
                        if current?.turns.isEmpty != false {
                            VStack(spacing: 12) {
                                AgentMark(agent: bot.identity, size: 56)
                                Text(bot.identity.name).font(.title2.weight(.semibold))
                                if current == nil, let origin = workspace.pendingAssignments[id],
                                   let room = workspace.data.rooms?.first(where: { $0.id == origin.room }) {
                                    Label(room.name, systemImage: "person.3")
                                    Text("Private assignment. Review the reply before sharing it with the group.")
                                        .font(.footnote).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                    Text(DisplayText.label((workspace.effectiveAgent(bot.identity).access ?? .off).rawValue))
                                        .font(.subheadline.weight(.medium))
                                }
                                Text(verbatim: bot.identity.instructions)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(4)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                        }
                        ForEach(current?.turns ?? []) { turn in
                            ConversationTurnView(
                                agent: bot.identity, turn: turn,
                                onEdit: { branch(turn, retry: false) },
                                onRetry: { branch(turn, retry: true) },
                                canRetry: workspace.running == nil && !bot.paused
                            )
                            .id(turn.id)
                        }
                    }
                    .padding(20)
                    .tactContentWidth(880)
                }
                .transcriptScroll()
                .openMessage(current?.turns.contains(where: { $0.id == focus }) == true ? focus : nil, using: reader)
            }
            .id(key)
            .scrollDismissesKeyboard(.interactively)
            .chatComposer {
                if bot.paused {
                    Button("Resume bot", systemImage: "play.fill") {
                        var next = bot
                        next.paused = false
                        workspace.saveBot(next)
                    }
                    .tactPrimaryAction()
                    .padding(.vertical, 8)
                } else {
                    ChatComposer(text: draft, conversationID: current?.id,
                                 agent: workspace.effectiveAgent(current?.agent ?? bot.identity), draftID: key) {
                        if let sent = workspace.sendToBot(id, session: current?.id) { session = sent }
                    }
                    .id(key)
                }
            }
            .navigationTitle(bot.identity.name)
            .navigationBarTitleDisplayMode(.inline)
            .chatTabVisibility()
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .principal) {
                    Button {
                        workspace.presentation = .identity(.bot(id))
                    } label: {
                        HStack(spacing: 6) {
                            AgentMark(agent: bot.identity, size: 26)
                            Text(bot.identity.name).font(.headline).lineLimit(1)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .foregroundStyle(.primary)
                    }
                    .accessibilityHint("Bot settings")
                }
                ToolbarItem(placement: profiles.primaryActionPlacement) {
                    Button("New chat", systemImage: "square.and.pencil") { session = nil }
                        .disabled(current == nil)
                }
                ToolbarOverflowMenu {
                    if let current, let origin = current.assignment,
                       let room = workspace.data.rooms?.first(where: { $0.id == origin.room }),
                       room.members.contains(id), room.messages.contains(where: { $0.id == origin.message }) {
                        Button("Open original message", systemImage: "arrow.uturn.backward") {
                            workspace.botPath = [.group(room.id, focus: origin.message)]
                        }
                        if let last = current.turns.last, last.status == "Completed", !last.reply.isEmpty {
                            Button("Draft reply to group", systemImage: "arrowshape.turn.up.left") {
                                workspace.returnAssignment(current.id, turn: last.id)
                            }
                        }
                    }
                    Button("Chat history", systemImage: "clock.arrow.circlepath") { history = true }
                    Button("New group with this bot", systemImage: "person.2.badge.plus") { creatingGroup = true }
                        .disabled(bot.paused)
                    Button("Bot settings", systemImage: "slider.horizontal.3") { workspace.presentation = .identity(.bot(id)) }
                }
            }
            .sheet(isPresented: $history) { BotSessions(id: id, selection: $session) }
            .sheet(isPresented: $creatingGroup) {
                GroupPicker(setup: GroupSetup(including: id)) { workspace.botPath.append(.group($0)) }
            }
        } else {
            ContentUnavailableView("Bot unavailable", systemImage: "text.bubble")
        }
    }

    private func branch(_ turn: Turn, retry: Bool) {
        if let next = workspace.branchBot(id, session: session, turn: turn, retry: retry) { session = next }
    }
}
