import SwiftUI

struct FirstChatGuide: View {
    @Environment(Workspace.self) private var workspace
    @Environment(Profiles.self) private var profiles
    @State private var started = false
    @State private var name = ""

    var body: some View {
        let agent = workspace.chatAgent
        let provider = workspace.data.provider(for: agent.id)
        VStack(alignment: .leading, spacing: 18) {
            TactBrand()
            if !started && provider.model.isEmpty {
                Text("Chat with an agent, give it a task, or bring bots together in a group.")
                Button("Get started") { started = true }.tactPrimaryAction()
            } else {
                Button { workspace.presentation = .providerSettings } label: {
                    Label(provider.model.isEmpty ? String(localized: "Connect a provider") :
                            provider.displayName + " · " + provider.model, systemImage: "cpu")
                }
                .frame(minHeight: 44)
                if provider.model.isEmpty {
                    Text("Choose a provider and a model. You can also write a draft now.")
                        .foregroundStyle(.secondary)
                } else {
                    personalDetails(agent)
                }
            }
            Button("Skip") { finish(personalize: false) }
                .frame(minHeight: 44)
        }
        .frame(maxWidth: 430, alignment: .leading)
        .onAppear { if name.isEmpty { name = profiles.name } }
    }

    @ViewBuilder private func personalDetails(_ agent: Agent) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Profile name").font(.subheadline)
            TextField("Profile name", text: $name).textFieldStyle(.roundedBorder)
        }
        if workspace.data.agents.count > 1 {
            Button { workspace.presentation = .chooseAgent } label: {
                LabeledContent("Default agent", value: agent.name)
            }
            .frame(minHeight: 44)
        }
        Button { workspace.presentation = .access(.agent(agent.id)) } label: {
            LabeledContent("Tool access", value: DisplayText.label((agent.access ?? .off).rawValue))
        }
        .frame(minHeight: 44)
        Text("Review tool access before your first message. Use / for commands or @ to start a private bot chat.")
            .font(.subheadline).foregroundStyle(.secondary)
        Button(workspace.draft.isEmpty ? String(localized: "Try a draft") : String(localized: "Keep my draft")) {
            finish(personalize: true)
        }
        .tactPrimaryAction()
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private func finish(personalize: Bool) {
        let previous = workspace.data
        if personalize { workspace.data.defaultAgent = workspace.chatAgent.id }
        workspace.data.skippedSetup = true
        guard workspace.save() else { workspace.data = previous; return }
        guard personalize else { return }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean != profiles.name { profiles.rename(clean) }
        if workspace.draft.isEmpty {
            workspace.draft = String(localized: "Help me plan my day. Ask about my priorities first.")
        }
    }
}
