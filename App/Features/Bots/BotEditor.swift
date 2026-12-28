import SwiftUI

struct BotEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var bot: ChatBot
    var created: ((UUID) -> Void)? = nil

    var body: some View {
        NavigationStack {
            Form {
                if created != nil {
                    Section {
                        Menu("Start from an agent", systemImage: "person.crop.rectangle.stack") {
                            ForEach(workspace.data.agents) { agent in
                                Button(agent.name) { bot.copyInstructions(from: agent) }
                            }
                        }
                    } footer: {
                        Text("Copy a name, appearance and instructions. Files, permissions and memory stay separate.")
                    }
                }
                AgentIdentitySection(agent: $bot.identity, title: "Bot")
                if created == nil {
                    Section {
                        NavigationLink {
                            ModelPicker(agentID: bot.id)
                        } label: {
                            let current = workspace.data.provider(for: bot.id)
                            LabeledContent("Model", value: current.model.isEmpty ? String(localized: "Choose model") : current.model)
                        }
                    }
                }
                AgentPermissionSection(agent: $bot.identity)
            }
            .navigationTitle(created == nil ? String(localized: "Edit bot") : String(localized: "New bot"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(created == nil ? String(localized: "Save") : String(localized: "Create")) {
                        bot.identity.name = bot.identity.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        // The nested picker can clear a legacy per-bot model override.
                        bot.model = workspace.data.bot(bot.id)?.model
                        bot.modelEndpoint = workspace.data.bot(bot.id)?.modelEndpoint
                        guard workspace.saveBot(bot) else { return }
                        dismiss()
                        created?(bot.id)
                    }
                    .disabled(bot.identity.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || bot.identity.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
