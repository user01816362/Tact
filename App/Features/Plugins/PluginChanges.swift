import SwiftUI

struct PluginChanges: View {
    let saved: [PluginServer.Tool]
    let available: [PluginServer.Tool]

    var body: some View {
        let missing = saved.filter { old in !available.contains { $0.name == old.name } }
        let changed = available.filter { new in saved.contains { $0.name == new.name && !$0.matches(new) } }
        let other = available.filter { new in !saved.contains { $0.name == new.name } }
        if !missing.isEmpty || !changed.isEmpty || !other.isEmpty {
            Section {
                ForEach(missing) { tool in
                    LabeledContent("Unavailable", value: tool.name)
                }
                ForEach(changed) { tool in
                    DisclosureGroup {
                        if let old = saved.first(where: { $0.name == tool.name }) {
                            Text("Previously allowed")
                            schema(old)
                        }
                        Text("Current definition")
                        schema(tool)
                    } label: {
                        LabeledContent("Changed", value: tool.name)
                    }
                }
                if !other.isEmpty {
                    LabeledContent("Outside saved selection", value: other.count.formatted())
                }
            } header: {
                Text("Compared with saved tools")
            } footer: {
                Text("Changed definitions need a new selection. Save to update access.")
            }
        }
    }

    private func schema(_ tool: PluginServer.Tool) -> some View {
        Text(verbatim: tool.summary + "\n" + tool.schema)
            .font(.caption.monospaced()).textSelection(.enabled)
    }
}
