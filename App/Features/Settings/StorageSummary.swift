import SwiftUI

struct StorageSummary: View {
    @Environment(Workspace.self) private var workspace
    @State private var sizes: [URL: StorageInventory] = [:]

    var body: some View {
        let history = workspace.root.appending(path: "Workspace.json")
        let agents = workspace.data.agents.map { Identity.agent($0.id) }
        let bots = workspace.data.botIdentities.map { Identity.bot($0.id) }
        let folders = (agents + bots).map { workspace.folder(for: $0) }
        let paths = [workspace.documents, history, workspace.attachments] + folders
        let usage = Usage(workspace.data)

        Section("On this device") {
            LabeledContent("Library", value: byteCount(workspace.documents))
            LabeledContent("Chat photos", value: byteCount(workspace.attachments))
            LabeledContent("History and settings", value: byteCount(history))
        }
        .task(id: Scan(paths: paths, revision: workspace.filesRevision)) {
            if let result = try? await StorageInventory.scan(paths), !Task.isCancelled { sizes = result }
        }
        Section {
            UsageRows(counts: usage.totals)
        } header: {
            Text("Saved activity")
        } footer: {
            Text("Counts include stopped and failed runs. They exclude copied context and don’t measure token costs.")
        }
        identities(agents, title: "Agents", usage: usage)
        identities(bots, title: "Bots", usage: usage)
    }

    @ViewBuilder
    private func identities(_ owners: [Identity], title: LocalizedStringKey, usage: Usage) -> some View {
        if !owners.isEmpty {
            Section(title) {
                ForEach(owners) { owner in
                    if let agent = owner.resolve(in: workspace.data) {
                        DisclosureGroup {
                            LabeledContent("Files and memory", value: byteCount(workspace.folder(for: owner)))
                            if let usage = sizes[workspace.folder(for: owner)] {
                                LabeledContent("Memory", value: usage.memory.formatted(.byteCount(style: .file)))
                                LabeledContent("System images", value: usage.images.formatted(.byteCount(style: .file)))
                            }
                            UsageRows(counts: usage.agents[owner.id] ?? Usage.Counts())
                            NavigationLink("Manage files and memory") { IdentityWorkspace(owner: owner) }
                        } label: {
                            HStack {
                                AgentMark(agent: agent, size: 30)
                                Text(agent.name)
                            }
                        }
                    }
                }
            }
        }
    }

    private struct Scan: Equatable {
        let paths: [URL]
        let revision: Int
    }

    private func byteCount(_ url: URL) -> String {
        sizes[url]?.total.formatted(.byteCount(style: .file)) ?? String(localized: "Calculating…")
    }
}
