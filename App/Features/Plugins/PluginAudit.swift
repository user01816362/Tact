import SwiftUI

struct PluginAudit: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    let servers: [PluginServer]
    @State private var checking = false
    @State private var results: [UUID: String] = [:]

    var body: some View {
        Section {
            Button("Check plugin compatibility") { checking = true }
                .disabled(checking || !servers.contains(where: { $0.enabled }))
            if checking { ProgressView() }
            ForEach(servers) { server in
                if let result = results[server.id] {
                    NavigationLink { ServerEditor(owner: owner, draft: ServerDraft(server)) } label: {
                        LabeledContent(server.name, value: result)
                    }
                }
            }
        } footer: {
            Text("Contact enabled servers to check saved tool definitions. Open a server and discover tools to review changes. Permissions stay unchanged.")
        }
        .onChange(of: servers) { checking = false; results = [:] }
        .task(id: checking) {
            guard checking else { return }
            defer { checking = false }
            results = [:]
            for server in servers where server.enabled {
                guard !Task.isCancelled, workspace.pluginOwner(owner)?.pluginServers?.contains(server) == true else { return }
                do {
                    let catalog = try await workspace.discoverPlugins(for: owner, draft: ServerDraft(server))
                    try Task.checkCancellation()
                    let compatible = server.tools.allSatisfy { saved in catalog.tools.contains { saved.matches($0) } }
                    results[server.id] = compatible ? String(localized: "Compatible") : String(localized: "Review changes")
                } catch {
                    if !Task.isCancelled { results[server.id] = String(localized: "Check failed") }
                }
            }
        }
    }
}
