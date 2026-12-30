import SwiftUI

struct FirstChatGuide: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        let agent = workspace.chatAgent
        let provider = workspace.data.provider(for: agent.id)
        VStack(alignment: .leading, spacing: 14) {
            AgentMark(agent: agent, size: 52)
            Text("Your first chat").font(.title2.bold())
            Button {
                workspace.presentation = .providerSettings
            } label: {
                Label(provider.model.isEmpty ? String(localized: "Add provider") : provider.displayName + " · " + provider.model,
                      systemImage: "cpu")
            }
            Button {
                workspace.presentation = .access(.agent(agent.id))
            } label: {
                Label(DisplayText.label((agent.access ?? .off).rawValue), systemImage: "hand.raised")
            }
            Text("Review tool access before your first message. Use / for commands or @ to start a private bot chat.")
                .font(.subheadline).foregroundStyle(.secondary)
            if !provider.model.isEmpty && workspace.draft.isEmpty {
                Button("Try a draft") {
                    workspace.draft = String(localized: "Help me plan my day. Ask about my priorities first.")
                }.tactPrimaryAction()
            }
            Button("Skip") {
                let prior = workspace.data.skippedSetup
                workspace.data.skippedSetup = true
                if !workspace.save() { workspace.data.skippedSetup = prior }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(workspace.running != nil)
    }
}
