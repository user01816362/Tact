import SwiftUI

struct StorageSummary: View {
    @Environment(Workspace.self) private var workspace
    @State private var sizes: [URL: Int64] = [:]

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
        .task(id: paths) {
            sizes = await Task.detached(priority: .utility) {
                var totals: [URL: Int64] = [:]
                for url in paths {
                    let children = (try? FileManager.default.contentsOfDirectory(
                        at: url, includingPropertiesForKeys: [.fileSizeKey]
                    )) ?? [url]
                    totals[url] = children.reduce(Int64(0)) { total, item in
                        total + Int64((try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                    }
                }
                return totals
            }.value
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

    private func byteCount(_ url: URL) -> String {
        sizes[url]?.formatted(.byteCount(style: .file)) ?? String(localized: "Calculating…")
    }
}
