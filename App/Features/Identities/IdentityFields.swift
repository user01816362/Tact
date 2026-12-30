import SwiftUI

struct AgentIdentitySection: View {
    @Binding var agent: Agent
    var title: LocalizedStringKey = "Agent"

    var includeInstructions = true

    var body: some View {
        Section(title) {
            HStack(spacing: 12) {
                AgentMark(agent: agent)
                TextField("Name", text: $agent.name)
                    .textContentType(.nickname)
            }
            TextField("Role (optional)", text: Binding(
                get: { agent.role ?? "" }, set: { agent.role = $0.isEmpty ? nil : $0 }
            ))
            NavigationLink {
                IdentitySymbolPicker(selection: $agent.symbol)
            } label: {
                LabeledContent("Icon") {
                    if let name = agent.symbol { Image(systemName: name) }
                    else { Text("Initials") }
                }
            }
            IdentityColorPicker(selection: $agent.accent)
        }
        if includeInstructions {
            Section("Instructions") {
                TextField("Instructions", text: $agent.instructions, axis: .vertical)
                    .lineLimit(5...12)
            }
        }
    }
}
