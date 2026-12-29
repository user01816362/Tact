import SwiftUI

struct ChatComposer: View {
    @State private var voice = InlineDictation()
    @Environment(Workspace.self) private var workspace
    @Environment(\.scenePhase) private var phase
    @Binding var text: String
    let conversationID: UUID?
    let agent: Agent
    var draftID: UUID?
    let send: () -> Void
    @State private var transferring = false
    @State private var metrics = false

    private var key: UUID { draftID ?? conversationID ?? agent.id }
    private var hasImages: Bool { workspace.images[key]?.isEmpty == false }
    private var canAutoSend: Bool {
        guard workspace.running == nil, !hasImages, agent.access != .automatic,
              !workspace.data.provider(for: agent.id).model.isEmpty else { return false }
        if let bot = workspace.data.bot(agent.id) {
            return !bot.paused && workspace.tab == .bots
        }
        return workspace.tab == .chat && workspace.chatAgent.id == agent.id && workspace.selected == conversationID
    }

    private var commands: ComposerActions {
        ComposerActions(workspace: workspace, agent: agent, conversation: conversationID, draftKey: key)
    }

    var body: some View {
        VStack(spacing: 0) {
            if !transferring && !voice.active {
                ComposerSuggestions(actions: commands, text: $text)
            }
            if let conversationID, !voice.active {
                FollowUpBar(id: conversationID, text: $text, enabled: !transferring)
            }
            AttachmentPreviews(key: key)
            if !voice.active {
                ComposerModelBar(agent: agent, conversationID: conversationID) { metrics = true }
            }
            MessageBar(prompt: "Message \(agent.name)", text: $text, conversationID: conversationID,
                       valid: !transferring, hasAttachments: hasImages, allowsAutomatic: canAutoSend,
                       voice: voice, send: submit) { dictate in
                ChatAttachmentMenu(text: $text, busy: $transferring, key: key, agent: agent, dictate: dictate)
            }
        }
        .tactContentWidth(880)
        .onChange(of: workspace.running) { previous, current in
            guard let conversationID, previous == conversationID, current == nil,
                  phase == .active, workspace.presentation == nil, !metrics,
                  workspace.data.readReplies == true, !voice.active,
                  let chat = workspace.data.chats.first(where: { $0.id == conversationID }),
                  !chat.isChannel, let turn = chat.turns.last, turn.status == "Completed",
                  chat.isBot ? workspace.tab == .bots : workspace.tab == .chat else { return }
            workspace.speech.read(turn.reply, id: turn.id, voice: workspace.data.replyVoice)
        }
        .onDisappear { workspace.speech.stop() }
        .sheet(isPresented: $metrics) {
            NavigationStack { ChatContext(agentID: agent.id, conversationID: conversationID) }
                .presentationDetents([.medium, .large])
        }
    }

    private func submit() {
        if let command = ChatCommand(rawValue: text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            commands.run(command)
        } else if text.hasPrefix("@"), !commands.matches(text).isEmpty {
            workspace.issue = String(localized: "Choose a bot above the message to open a private draft.")
        } else {
            send()
        }
    }
}
