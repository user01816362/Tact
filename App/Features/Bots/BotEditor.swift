import SwiftUI

struct BotEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var bot: ChatBot
    let created: (UUID) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Menu("Start from an agent", systemImage: "person.crop.rectangle.stack") {
                        ForEach(workspace.data.agents) { agent in
                            Button(agent.name) { bot.copyInstructions(from: agent) }
                        }
                    }
                } footer: {
                    Text("Copy a name, appearance and instructions. Files, permissions and memory stay separate.")
                }
                AgentIdentitySection(agent: $bot.identity, title: "Bot")
                AgentPermissionSection(isBot: true, agent: $bot.identity)
            }
            .navigationTitle("New bot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        bot.identity.name = bot.identity.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard workspace.saveBot(bot) else { return }
                        dismiss()
                        created(bot.id)
                    }
                    .disabled(bot.identity.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || bot.identity.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
