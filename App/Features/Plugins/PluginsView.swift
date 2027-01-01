import SwiftUI

struct PluginsView: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    private enum Page { case browse, installed, connections }
    @State private var page = Page.browse
    @State private var query = ""

    var body: some View {
        if let owner = workspace.pluginOwner(id) {
            let servers = owner.pluginServers ?? []
            List {
                HStack {
                    AgentMark(agent: owner, size: 30)
                    Text(verbatim: owner.name)
                    Spacer()
                    Text(DisplayText.label((owner.access ?? .off).rawValue)).font(.caption).foregroundStyle(.secondary)
                }
                NavigationLink { SkillLibraryView(owner: id) } label: {
                    Label("Skills", systemImage: "book.closed")
                }
                Picker("Plugins", selection: $page) {
                    Text("Browse").tag(Page.browse)
                    Text("Installed").tag(Page.installed)
                    Text("Connections").tag(Page.connections)
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                if page == .installed {
                    if !servers.isEmpty { PluginAudit(owner: id, servers: servers) }
                    Section("Installed") {
                        if servers.isEmpty { Text("No plugins installed").foregroundStyle(.secondary) }
                        ForEach(servers) { server in
                            NavigationLink {
                                ServerEditor(owner: id, draft: ServerDraft(server))
                            } label: {
                                PluginIcon(address: server.icon)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(verbatim: server.name)
                                    Text(verbatim: server.endpoint).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                                }
                                if !server.enabled { Text("Off").foregroundStyle(.secondary) }
                            }
                        }
                    }
                } else if page == .connections {
                    Section {
                        NavigationLink { RepositoryView(owner: id) } label: {
                            Label("GitHub", systemImage: "point.3.connected.trianglepath.dotted")
                        }
                        NavigationLink { ChannelSettings(agent: owner) } label: {
                            Label("Channels", systemImage: "bubble.left.and.bubble.right")
                        }
                        NavigationLink {
                            if let identity = workspace.data.identity(for: id) { ToolAccessView(owner: identity) }
                        } label: {
                            LabeledContent("Tool access", value: DisplayText.label((owner.access ?? .off).rawValue))
                        }
                    } header: {
                        Text("Connections")
                    } footer: {
                        Text("YOLO runs enabled tools without approval. Only connect servers you trust.")
                    }
                } else {
                    PluginSearch(owner: id, servers: servers, query: $query)
                }
            }
            .navigationTitle("Plugins")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if servers.count < PluginServer.maximumServers {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink { ServerEditor(owner: id, draft: ServerDraft()) } label: {
                            Label("Add tool server", systemImage: "plus")
                        }
                    }
                }
            }
            .onChange(of: servers.count) { before, after in
                if after > before { page = .installed; query = "" }
            }
        }
    }
}
