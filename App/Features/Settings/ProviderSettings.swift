import SwiftUI

struct ProviderSettings: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    var showsCancel = false
    @State private var editor: ConnectionEditor?
    @State private var proxy = false
    @State private var removing: Provider?

    private struct ConnectionEditor: Identifiable {
        let id = UUID()
        let value: Provider
        let originalEndpoint: String?
    }

    var body: some View {
        List {
            if !workspace.data.connections.isEmpty {
                Section {
                    ForEach(workspace.data.orderedProviders(), id: \.endpoint) { connection in
                        HStack {
                            Button {
                                workspace.setDefault(connection)
                            } label: {
                                ProviderLabel(provider: connection, selected: connection.endpoint == workspace.data.provider.endpoint)
                            }
                            .buttonStyle(.plain)
                            .disabled(!workspace.canChangeConnections)
                            Button("Edit provider", systemImage: "info.circle") {
                                editor = ConnectionEditor(value: connection, originalEndpoint: connection.endpoint)
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .frame(minWidth: 44, minHeight: 44)
                        }
                        .swipeActions(allowsFullSwipe: false) {
                            if workspace.canChangeConnections {
                                Button("Delete", systemImage: "trash", role: .destructive) { removing = connection }
                            }
                        }
                    }
                } header: {
                    Text("Saved providers")
                } footer: {
                    Text("Tap a provider to make it the profile default. Agents and bots can choose their own models in chat.")
                }
            }
            Section {
                ForEach(Provider.presetEndpoints, id: \.endpoint) { preset in
                    if !workspace.data.connections.contains(where: { $0.endpoint == preset.endpoint }) {
                        Button {
                            add(preset.endpoint)
                        } label: {
                            Label(preset.name, systemImage: "plus.circle")
                        }
                    }
                }
                Button("Custom provider", systemImage: "server.rack") { add("") }
                Button(workspace.proxyAccess.client == nil ? String(localized: "CLIProxyAPI sign-in") : String(localized: "Resume sign-in"),
                       systemImage: "person.badge.key") { proxy = true }
            } header: {
                Text("Add provider")
            } footer: {
                Text("Use a compatible HTTPS chat endpoint. Credentials are kept in Keychain for this profile and endpoint.")
            }
        }
        .navigationTitle("Providers")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if workspace.data.connections.count > 1 {
                ToolbarItem(placement: .topBarTrailing) { ProviderOrderMenu() }
            }
            if showsCancel {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .sheet(isPresented: $proxy, onDismiss: {
            if workspace.proxyAccess.minimized {
                if workspace.presentation != nil { workspace.presentation = nil }
                else if showsCancel { dismiss() }
            }
        }) { ProxySignIn() }
        .sheet(item: $editor) { item in
            NavigationStack { ProviderEditor(provider: item.value, original: item.originalEndpoint) }
        }
        .confirmationDialog("Remove provider?", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), presenting: removing) { connection in
            Button("Remove", role: .destructive) {
                do { try workspace.removeConnection(connection) }
                catch { workspace.issue = error.localizedDescription }
            }
        } message: { _ in
            Text("This deletes its key and model choices. Affected chats will use the profile default.")
        }
    }

    private func add(_ endpoint: String) {
        let provider = Provider(namespace: workspace.data.provider.namespace, endpoint: endpoint)
        editor = ConnectionEditor(value: provider, originalEndpoint: nil)
    }
}

struct ProviderLabel: View {
    let provider: Provider
    let selected: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selected ? Color.primary : Color.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: provider.displayName).font(.headline)
                Text(verbatim: provider.model).font(.subheadline).foregroundStyle(.secondary)
                if let host = provider.url?.host {
                    Text(verbatim: host).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contentShape(Rectangle())
    }
}
