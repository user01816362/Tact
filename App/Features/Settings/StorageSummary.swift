import SwiftUI

struct StorageSummary: View {
    @Environment(Workspace.self) private var workspace
    @State private var sizes: [URL: Int64] = [:]

    var body: some View {
        let history = workspace.root.appending(path: "Workspace.json")
        let folders = workspace.data.participants.map { AgentTools(id: $0.id, base: workspace.root).root }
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
        Section("Agents and bots") {
            ForEach(workspace.data.participants) { agent in
                DisclosureGroup {
                    let folder = AgentTools(id: agent.id, base: workspace.root).root
                    LabeledContent("Files and memory", value: byteCount(folder))
                    UsageRows(counts: usage.agents[agent.id] ?? Usage.Counts())
                    NavigationLink("Manage files and memory") { AgentWorkspace(agent: agent) }
                } label: {
                    HStack {
                        AgentMark(agent: agent, size: 30)
                        Text(agent.name)
                    }
                }
            }
        }
    }

    private func byteCount(_ url: URL) -> String {
        sizes[url]?.formatted(.byteCount(style: .file)) ?? String(localized: "Calculating…")
    }
}

private struct UsageRows: View {
    let counts: Usage.Counts

    var body: some View {
        LabeledContent("Direct requests", value: counts.direct.formatted())
        LabeledContent("Bot requests", value: counts.bot.formatted())
        LabeledContent("Group replies", value: counts.group.formatted())
        if counts.tokens != nil { TokenRows(usage: counts.tokens) }
    }
}
