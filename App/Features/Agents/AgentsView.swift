import SwiftUI

struct AgentsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var editor: Agent?

    var body: some View {
        NavigationStack {
            List(workspace.data.agents) { agent in
                Button {
                    workspace.start(agent)
                } label: {
                    VStack(alignment: .leading) {
                        Text(agent.name).font(.headline)
                        Text(agent.instructions).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .swipeActions { Button("Edit") { editor = agent } }
            }
            .navigationTitle("Agents")
            .toolbar { Button("Add agent", systemImage: "plus") { editor = Agent(name: "", instructions: "") } }
            .sheet(item: $editor) { AgentEditor(agent: $0) }
        }
    }
}

private struct AgentEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var agent: Agent

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $agent.name)
                TextField("Instructions", text: $agent.instructions, axis: .vertical).lineLimit(5...20)
            }
            .navigationTitle("Agent")
            .toolbar {
                Button("Save") {
                    if let i = workspace.data.agents.firstIndex(where: { $0.id == agent.id }) {
                        workspace.data.agents[i] = agent
                    } else { workspace.data.agents.append(agent) }
                    workspace.save()
                    dismiss()
                }.disabled(agent.name.isEmpty || agent.instructions.isEmpty)
            }
        }
    }
}
