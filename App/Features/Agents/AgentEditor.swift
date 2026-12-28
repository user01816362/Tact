import SwiftUI

struct AgentEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var agent: Agent

    var body: some View {
        NavigationStack {
            Form {
                AgentIdentitySection(agent: $agent)
                AgentPermissionSection(agent: $agent)
            }
            .navigationTitle(agent.name.isEmpty ? String(localized: "New agent") : String(localized: "Edit agent"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        agent.name = agent.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let index = workspace.data.agents.firstIndex(where: { $0.id == agent.id }) {
                            workspace.data.agents[index] = agent
                        } else {
                            workspace.data.agents.append(agent)
                        }
                        workspace.save()
                        dismiss()
                    }
                    .disabled(agent.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              || agent.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

}
