import SwiftUI

struct ChatComposer: View {
    @State private var voice = InlineDictation()
    @Environment(Workspace.self) private var workspace
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    @Binding var text: String
    let conversationID: UUID?
    let agent: Agent
    var draftID: UUID?
    let send: () -> Void
    @State private var remoteVoice: Transcription?
    @State private var transferring = false
    @State private var metrics = false

    private var key: UUID { draftID ?? conversationID ?? agent.id }
    private var hasImages: Bool { workspace.images[key]?.isEmpty == false }
    private var canAutoSend: Bool {
        guard workspace.running == nil, !hasImages, agent.access != .automatic,
              workspace.data.participants.first(where: { $0.id == agent.id })?.access != .automatic,
              conversationID.flatMap({ workspace.parallelReplies[$0] }) == nil,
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
            if let service = workspace.data.transcription, service.destination != nil, canAutoSend, conversationID != nil,
               (voice.active && voice.startedEmpty || remoteVoice != nil) {
                Toggle("Voice conversation", isOn: Binding(
                    get: { remoteVoice == service }, set: { remoteVoice = $0 ? service : nil }
                ))
                .font(.subheadline).padding(.horizontal)
                Text("Review each upload and send the transcript yourself. Listening resumes after the spoken reply.")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal)
            }
            if voice.active && voice.listening && voice.host == nil && voice.startedEmpty &&
                canAutoSend && conversationID != nil {
                Toggle("Voice conversation", isOn: Binding(get: { voice.handsFree }, set: {
                    voice.handsFree = $0
                    voice.automatic = $0
                }))
                .font(.subheadline)
                .padding(.horizontal)
                .accessibilityHint("Send after four seconds of silence and listen again after the spoken reply.")
                if voice.handsFree {
                    Text("Auto-send after 4 seconds without changes. Listening resumes after each spoken reply.")
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal)
                }
            } else if voice.awaitingReply != nil {
                Button("End voice conversation", systemImage: "mic.slash") { endVoice() }
            }
            if !voice.active {
                ComposerModelBar(agent: agent, conversationID: conversationID) { metrics = true }
            }
            MessageBar(prompt: "Message \(agent.name)", text: $text, conversationID: conversationID,
                       valid: !transferring, hasAttachments: hasImages, allowsAutomatic: canAutoSend,
                       allowsParallel: (hasImages || !text.isEmpty) &&
                           workspace.canSendAlongside(owner: agent.id, conversation: conversationID),
                       voice: voice, send: submit) { dictate in
                ChatAttachmentMenu(text: $text, busy: $transferring, key: key, agent: agent, dictate: dictate)
            }
        }
        .tactContentWidth(880)
        .onChange(of: workspace.running) { previous, current in
            if current != nil { return }
            let awaiting = voice.awaitingReply
            voice.awaitingReply = nil
            guard let conversationID, previous == conversationID,
                  phase == .active, workspace.presentation == nil, !metrics,
                  !voice.active,
                  let chat = workspace.data.chats.first(where: { $0.id == conversationID }),
                  !chat.isChannel, let turn = chat.turns.last, turn.status == "Completed",
                  chat.isBot ? workspace.tab == .bots : workspace.tab == .chat else { return }
            let resume = awaiting == turn.id && !turn.reply.isEmpty
            guard resume || workspace.data.readReplies == true else { return }
            workspace.speech.read(turn.reply, id: turn.id, voice: workspace.data.replyVoice) {
                guard resume, phase == .active, workspace.presentation == nil, !metrics,
                      !transferring, text.isEmpty, canAutoSend, !voice.active,
                      workspace.data.transcription == remoteVoice, !workspace.activeRun(conversationID),
                      workspace.data.chats.first(where: { $0.id == conversationID })?.turns.last?.id == turn.id
                else { return }
                voice.begin(locale: locale, draft: $text, workspace: workspace)
                voice.handsFree = true
                voice.automatic = remoteVoice == nil
            }
        }
        .onChange(of: workspace.data.transcription) { endVoice() }
        .onChange(of: voice.active) {
            if !voice.active && remoteVoice != nil && text.isEmpty && voice.awaitingReply == nil { remoteVoice = nil }
        }
        .onChange(of: workspace.tab) { endVoice() }
        .onChange(of: phase) { if phase != .active { endVoice() } }
        .onChange(of: workspace.presentation != nil || metrics) { if workspace.presentation != nil || metrics { endVoice() } }
        .onChange(of: voice.automatic) { if !voice.automatic && remoteVoice == nil { voice.handsFree = false } }
        .onDisappear { endVoice() }
        .sheet(isPresented: $metrics) {
            NavigationStack { ChatContext(agentID: agent.id, conversationID: conversationID) }
                .presentationDetents([.medium, .large])
        }
    }

    private func endVoice() {
        remoteVoice = nil
        voice.awaitingReply = nil
        if voice.handsFree { voice.stop() }
        workspace.speech.stop()
    }

    private func submit() {
        if let command = ChatCommand(rawValue: text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            commands.run(command)
        } else if text.hasPrefix("@"), !commands.matches(text).isEmpty {
            workspace.issue = String(localized: "Choose a bot above the message to open a private draft.")
        } else {
            let continueVoice = remoteVoice != nil && remoteVoice == workspace.data.transcription && canAutoSend
            send()
            if continueVoice, let conversationID, workspace.running == conversationID {
                voice.awaitingReply = workspace.data.chats.first { $0.id == conversationID }?.turns.last?.id
            }
        }
    }
}
