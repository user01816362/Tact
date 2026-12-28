import SwiftUI

struct BotEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var bot: ChatBot
    @State private var bindCurrentProvider = false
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
                Section {
                    TextField("Use \(workspace.data.provider.model)", text: Binding(
                        get: { bot.model ?? "" },
                        set: { bot.model = $0; bindCurrentProvider = true }
                    ))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    if let endpoint = bot.modelEndpoint, endpoint != workspace.data.provider.endpoint,
                       bot.model != nil && !bindCurrentProvider {
                        Text("This saved model belongs to another provider. Chats currently use the profile model.")
                            .font(.footnote).foregroundStyle(.secondary)
                        Button("Use this ID with the current provider") { bindCurrentProvider = true }
                    }
                } header: {
                    Text("Model ID")
                } footer: {
                    Text("Leave blank to follow the profile. A custom model applies to the current provider only.")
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
                        let model = bot.model?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        bot.model = model.isEmpty ? nil : model
                        if bindCurrentProvider || bot.model != workspace.data.bot(bot.id)?.model {
                            bot.modelEndpoint = model.isEmpty ? nil : workspace.data.provider.endpoint
                        }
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
