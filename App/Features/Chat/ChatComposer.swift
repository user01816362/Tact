import SwiftUI

struct ChatComposer: View {
    @State private var voice = InlineDictation()
    @Environment(Workspace.self) private var workspace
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
