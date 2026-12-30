import SwiftUI

struct WorkflowWatches: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        if let watches = workspace.data.watches, !watches.isEmpty {
            Section("Remote runs") {
                ForEach(watches) { item in
                    NavigationLink {
                        WorkflowWatchDetail(id: item.id)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: item.repository + " #" + String(item.run))
                            if workspace.repositories[item.owner]?.name != item.repository && !item.completed {
                                Text("Reconnect this repository for live status.").font(.caption)
                            } else if let event = item.events.last {
                                Text(verbatim: event.status).font(.caption)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct WorkflowWatchDetail: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var prompt = ""
    @State private var removing = false

    var body: some View {
        if let item = workspace.data.watches?.first(where: { $0.id == id }) {
            List {
                Section {
                    LabeledContent("Run ID", value: String(item.run))
                    NavigationLink("Run details") {
                        HostedRunView(owner: item.owner, name: item.repository, runID: item.run)
                    }
                }
                if !item.completed, let owner = workspace.data.identity(for: item.owner),
                   let agent = owner.resolve(in: workspace.data) {
                    let provider = workspace.data.provider(for: owner.id)
                    Section {
                        Text(verbatim: agent.name + " · " + provider.model)
                        if let follow = item.followUp {
                            Text(verbatim: follow.prompt)
                            Button("Cancel follow-up", role: .destructive) { workspace.editWatch(id) }
                        } else {
                            TextField("Message", text: $prompt, axis: .vertical)
                            Button("Send when finished") {
                                workspace.editWatch(id, followUp: ScheduledPrompt(owner: owner.id, bot: owner.isBot,
                                    instructions: agent.instructions, endpoint: provider.endpoint, model: provider.model,
                                    prompt: prompt, date: Date()))
                            }
                            .disabled(provider.model.isEmpty || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                      prompt.utf8.count > 8000 || workspace.data.bot(owner.id)?.paused == true)
                        }
                    } footer: {
                        Text("When Tact observes completion, send this message and the run status once in a new chat without tools. Keep this profile open and connected. Provider charges may apply.")
                    }
                }
                ForEach(item.events.reversed()) { event in
                    LabeledContent(event.status, value: event.date.formatted())
                }
                Button("Stop tracking", role: .destructive) { removing = true }
                    .confirmationDialog("Remove local history and follow-up? The remote run will continue.", isPresented: $removing, titleVisibility: .visible) {
                        Button("Stop tracking", role: .destructive) { workspace.editWatch(id, remove: true); dismiss() }
                    }
            }
            .navigationTitle(item.repository)
        }
    }
}
