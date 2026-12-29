import SwiftUI

struct OptionalToolSections: View {
    let isBot: Bool
    @Binding var agent: Agent

    var body: some View {
        Section {
            ForEach(ToolSpec.workspaceTools) { tool in
                grant(tool)
                if tool.id == "browser_open", agent.extraGrants?.contains(tool.id) == true {
                    TextField("Allowed HTTPS site", text: Binding(
                        get: { agent.browserOrigin ?? "" }, set: { agent.browserOrigin = $0 }
                    ))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    if agent.allowedSite == nil { Text("Enter an HTTPS origin without a path.").font(.caption) }
                }
            }
        } header: {
            Text("Browser and downloads")
        } footer: {
            Text("Navigation uses this identity’s cookies and returns the page title. Watch or close pages in Activity. Downloads use direct sources you saved.")
        }
        Section {
            ForEach(ToolSpec.team.filter { isBot || $0.id == "create_bot" }) { tool in
                grant(tool)
            }
        } header: {
            Text("Team permissions")
        } footer: {
            Text("Private chats only. Leaders can see directory and inbox previews when allowed. Inviting a bot shares earlier messages. YOLO skips review.")
        }
    }

    private func grant(_ tool: ToolSpec) -> some View {
        Toggle(DisplayText.label(tool.title), isOn: Binding(
            get: { agent.extraGrants?.contains(tool.id) == true },
            set: { enabled in
                var grants = agent.extraGrants ?? []
                if enabled { grants.insert(tool.id) } else { grants.remove(tool.id) }
                agent.extraGrants = grants
            }
        ))
    }
}
