import SwiftUI

struct AgentsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var editor: Agent?

    var body: some View {
        NavigationStack {
            List(workspace.data.agents) { agent in
                NavigationLink { AgentWorkspace(agent: agent) } label: {
                    VStack(alignment: .leading) {
                        Text(agent.name).font(.headline)
                        Text(agent.instructions).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .swipeActions { Button("Edit") { editor = agent } }
                Button("Chat with \(agent.name)", systemImage: "bubble.left") { workspace.start(agent) }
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
                Picker("Tool access", selection: Binding(get: { agent.access ?? .off }, set: { agent.access = $0 })) {
                    ForEach(Access.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Text("New chats use these permissions. YOLO lets the model read and overwrite this agent’s files and memory without asking. Results go to the selected provider.")
                    .font(.footnote).foregroundStyle(.secondary)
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
