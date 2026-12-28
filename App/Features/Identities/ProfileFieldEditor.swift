import SwiftUI

struct ProfileFieldEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: Identity
    @State var item: Agent
    let instructions: Bool
    @State private var failure = false

    var body: some View {
        Form {
            if instructions {
                Section {
                    TextEditor(text: $item.instructions)
                        .frame(minHeight: 230)
                        .accessibilityLabel("Instructions")
                } footer: {
                    Text("Saved instructions apply to new chats. Existing chats keep their original instructions.")
                }
            } else {
                AgentIdentitySection(agent: $item, title: owner.isBot ? "Bot" : "Agent", includeInstructions: false)
            }
            if failure { Text("Couldn’t save changes.").foregroundStyle(.red) }
        }
        .navigationTitle(instructions ? String(localized: "Instructions") : String(localized: "Name and appearance"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    let saved = workspace.updateIdentity(owner) { latest in
                        if instructions {
                            latest.instructions = item.instructions
                        } else {
                            latest.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                            latest.role = item.role?.trimmingCharacters(in: .whitespacesAndNewlines)
                            latest.symbol = item.symbol
                            latest.accent = item.accent
                        }
                    }
                    if saved { dismiss() } else { failure = true }
                }
                .disabled((instructions ? item.instructions : item.name).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
