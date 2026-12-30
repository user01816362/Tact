import SwiftUI

struct ServerEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: UUID
    @State var draft: ServerDraft
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var query = ""
    @State private var selectedOnly = false
    @State private var removing = false

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $draft.name)
                TextField("HTTPS endpoint", text: $draft.endpoint)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .onChange(of: draft.endpoint) {
                        draft.icon = nil
                        draft.keepLogin = false
                        draft.token = ""
                        draft.invalidate()
                    }
                if draft.keepLogin {
                    Button("Replace access token") { draft.keepLogin = false; draft.invalidate() }
                } else {
                    SecureField("Bearer token (optional)", text: $draft.token)
                        .textInputAutocapitalization(.never)
                        .onChange(of: draft.token) { draft.invalidate() }
                }
                Toggle("Enabled", isOn: $draft.enabled)
                Button("Discover tools", systemImage: "arrow.clockwise") {
                    errorMessage = nil
                    loading = true
                }
                .disabled(PluginServer.url(draft.address) == nil)
                if loading { ProgressView() }
                if let errorMessage { Text(DisplayText.label(errorMessage)).foregroundStyle(.red) }
            } footer: {
                Text("Use an HTTPS MCP endpoint. Tokens stay in Keychain for this identity.")
            }
            if draft.discovered {
                if draft.sameAccount, let previous = draft.original {
                    PluginChanges(saved: previous.tools, available: draft.available)
                }
                tools
            }
            if let server = draft.original {
                Button("Remove server", role: .destructive) { removing = true }
                    .confirmationDialog("Remove server?", isPresented: $removing) {
                        Button("Remove", role: .destructive) {
                            do { try workspace.removePlugin(for: owner, server: server); dismiss() }
                            catch { errorMessage = error.localizedDescription }
                        }
                    }
            }
        }
        .disabled(loading)
        .autocorrectionDisabled()
        .navigationTitle("Tool server")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do { try workspace.savePlugin(for: owner, draft: draft); dismiss() }
                    catch { errorMessage = error.localizedDescription }
                }
                .disabled(!draft.canSave || loading)
            }
        }
        .task(id: loading) {
            guard loading else { return }
            defer { loading = false }
            do {
                let catalog = try await workspace.discoverPlugins(for: owner, draft: draft)
                try Task.checkCancellation()
                draft.apply(catalog)
            } catch {
                if !Task.isCancelled { errorMessage = Workspace.failureMessage(error) }
            }
        }
    }

    private var tools: some View {
        Section {
            if draft.available.isEmpty { Text("No compatible tools found.") }
            if !draft.available.isEmpty {
                TextField("Search tools", text: $query).textInputAutocapitalization(.never)
                Toggle("Selected only", isOn: $selectedOnly)
            }
            let visible = draft.available.filter { tool in
                (!selectedOnly || draft.selected.contains(tool.id)) &&
                (query.isEmpty || tool.name.localizedStandardContains(query) || tool.summary.localizedStandardContains(query))
            }
            if !draft.available.isEmpty && visible.isEmpty { Text("No results") }
            ForEach(visible) { tool in
                Toggle(isOn: Binding(
                    get: { draft.selected.contains(tool.id) },
                    set: { allow in
                        if allow { draft.selected.insert(tool.id) } else { draft.selected.remove(tool.id) }
                    }
                )) {
                    Text(verbatim: tool.name)
                    if !tool.summary.isEmpty { Text(verbatim: tool.summary) }
                }
                .disabled(!draft.selected.contains(tool.id) && draft.selected.count >= PluginServer.maximumTools)
                DisclosureGroup("Input schema") {
                    Text(verbatim: tool.schema).font(.caption.monospaced()).textSelection(.enabled)
                }
            }
        } header: {
            Text("Allowed tools")
        } footer: {
            Text("Select up to 12 tools. Unsupported tools are hidden.")
        }
    }
}
