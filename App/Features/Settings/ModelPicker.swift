import SwiftUI

struct ModelPicker: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let agentID: UUID
    @State private var choice: Provider?
    @State private var account: Provider?
    @State private var key = ""
    @State private var choosing = false
    @State private var failure: String?

    var body: some View {
        let active = workspace.data.provider(for: agentID)
        let selection = Binding(get: { choice ?? active }, set: { choice = $0 })
        Form {
            if !active.model.isEmpty {
                Section {
                    LabeledContent("Model", value: selection.wrappedValue.model)
                    ModelOptions(provider: selection)
                    if choice != nil || workspace.data.modelChoices?[agentID] != nil || workspace.data.bot(agentID)?.model != nil {
                        Button("Use profile default") {
                            if workspace.selectModel(nil, for: agentID) { dismiss() }
                        }
                    }
                } header: {
                    Text(verbatim: selection.wrappedValue.displayName)
                } footer: {
                    Text("This choice applies to all chats with this agent or bot, including groups.")
                }
                Section("Choose a provider") {
                    ForEach(workspace.data.orderedProviders(active: selection.wrappedValue.endpoint), id: \.endpoint) { item in
                        Button {
                            do {
                                key = try item.key()
                                guard !key.isEmpty else { throw Provider.Failure.configuration }
                                account = item.endpoint == selection.wrappedValue.endpoint ? selection.wrappedValue : item
                                choosing = true
                            } catch { failure = error.localizedDescription }
                        } label: {
                            let selected = selection.wrappedValue.endpoint == item.endpoint
                            ProviderLabel(provider: selected ? selection.wrappedValue : item, selected: selected)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Section {
                NavigationLink("Manage providers") { ProviderSettings() }
                if let failure { Text(DisplayText.label(failure)).foregroundStyle(.red) }
            }
        }
        .disabled(!workspace.canSelectModel(for: agentID))
        .navigationTitle("Choose model")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Use model") {
                    if workspace.selectModel(selection.wrappedValue, for: agentID) { dismiss() }
                }
                .disabled(!workspace.canSelectModel(for: agentID) || selection.wrappedValue.model.isEmpty)
            }
        }
        .task(id: agentID) {
            guard choice == nil else { return }
            do { try await workspace.refreshModel(for: agentID) }
            catch {
                if !Task.isCancelled {
                    failure = String(localized: "Couldn’t refresh model details. Showing saved information.")
                }
            }
        }
        .onChange(of: workspace.data.connections.map(\.endpoint)) { choice = nil }
        .navigationDestination(isPresented: $choosing) {
            if let account {
                LiveModelList(provider: account, token: key) { model in
                    var next = account
                    next.select(model)
                    choice = next
                    choosing = false
                    failure = nil
                }
            }
        }
    }
}
