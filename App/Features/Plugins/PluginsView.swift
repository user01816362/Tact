import SwiftUI

struct PluginsView: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID

    var body: some View {
        if let owner = workspace.pluginOwner(id) {
            let servers = owner.pluginServers ?? []
            List {
                Section {
                    NavigationLink {
                        ConnectionsView(agent: owner)
                    } label: {
                        Label("Channels", systemImage: "bubble.left.and.bubble.right")
                    }
                    NavigationLink {
                        Form {
                            AgentPermissionSection(agent: Binding(
                                get: { workspace.pluginOwner(id) ?? owner },
                                set: { workspace.saveToolAccess($0) }
                            ))
                        }
                        .navigationTitle("Tool access")
                        .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        LabeledContent("Tool access", value: DisplayText.label((owner.access ?? .off).rawValue))
                    }
                } footer: {
                    Text("YOLO runs enabled tools without approval. Only connect servers you trust.")
                }
                Section {
                    ForEach(servers) { server in
                        NavigationLink {
                            ServerEditor(owner: id, draft: ServerDraft(server))
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: server.name)
                                Text(verbatim: server.endpoint).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                            }
                            if !server.enabled { Text("Off").foregroundStyle(.secondary) }
                        }
                    }
                    if servers.count < PluginServer.maximumServers {
                        NavigationLink {
                            PluginSearch(owner: id)
                        } label: {
                            Label("Find plugins", systemImage: "magnifyingglass")
                        }
                        NavigationLink {
                            ServerEditor(owner: id, draft: ServerDraft())
                        } label: {
                            Label("Add tool server", systemImage: "plus.circle")
                        }
                    }
                } header: {
                    Text("MCP servers")
                } footer: {
                    Text("Selected tool descriptions go to the model. Tool arguments go to the server when a tool runs. New grants apply to new chats.")
                }
            }
            .navigationTitle("Plugins")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
