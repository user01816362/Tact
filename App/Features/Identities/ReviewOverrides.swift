import SwiftUI

struct ReviewOverrides: View {
    @Binding var agent: Agent

    var body: some View {
        Section {
            NavigationLink {
                List(agent.permittedTools.filter { !ToolSpec.mandatoryReview.contains($0.id) }) { tool in
                    Toggle(isOn: Binding(
                        get: { agent.reviewTools?.contains(tool.id) == true },
                        set: { review in
                            var next = agent.reviewTools ?? []
                            if review { next.insert(tool.id) } else { next.remove(tool.id) }
                            agent.reviewTools = next
                        }
                    )) {
                        Text(verbatim: agent.pluginTitle(for: tool.id) ?? DisplayText.label(tool.title))
                    }
                }
                .navigationTitle("Always ask")
            } label: {
                Label("Always ask", systemImage: "hand.raised")
            }
        } footer: {
            Text("Choose tools that still need your approval in automatic mode. Removing a restriction applies to new chats.")
        }
    }
}
