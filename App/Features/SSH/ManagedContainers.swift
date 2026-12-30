import SwiftUI

struct ManagedContainers: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    let login: SSHLogin
    @State private var items: [ManagedContainer] = []
    @State private var pending: ManagedContainer?
    @State private var busy = false
    @State private var issue: String?

    var body: some View {
        List {
            Section {
                if busy { ProgressView() }
                if let issue { Text(verbatim: issue).foregroundStyle(.secondary) }
                if items.isEmpty && !busy && issue == nil { Text("No results") }
                ForEach(items) { item in
                    Button { pending = item } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: item.name).font(.subheadline.monospaced())
                            if item.state == "running" { Text("Stop container") }
                            else { Text("Start container") }
                        }
                    }
                }
            } footer: {
                Text("Tact checks the workspace label and offline network mode before starting or stopping a container. Files stay on the server.")
            }
            .disabled(busy || workspace.running != nil || !workspace.parallelReplies.isEmpty)
        }
        .navigationTitle("Managed containers")
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Change container state?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), titleVisibility: .visible, presenting: pending) { item in
            Button(item.state == "running" ? String(localized: "Stop container") : String(localized: "Start container")) {
                Task { await load(item) }
            }
        } message: { item in Text(verbatim: login.label + "\n" + item.name) }
    }

    private func load(_ item: ManagedContainer? = nil) async {
        guard !busy, case .host = login.shell, workspace.ssh[owner]?.id == login.id else { return }
        busy = true
        issue = nil
        defer { busy = false }
        do {
            if let item {
                guard workspace.running == nil, workspace.parallelReplies.isEmpty else { throw SSHFailure.invalid }
                let result = try await SSHCommand.run(item.change(profile: workspace.profile, owner: owner), login: login)
                guard result.status == 0 else { throw SSHFailure.invalid }
            }
            try Task.checkCancellation()
            guard workspace.ssh[owner]?.id == login.id else { throw SSHFailure.invalid }
            let command = ManagedContainer.list(profile: workspace.profile, owner: owner)
            let result = try await SSHCommand.run(command, login: login)
            guard result.status == 0, workspace.ssh[owner]?.id == login.id else { throw SSHFailure.invalid }
            items = result.output.split(whereSeparator: { $0.isNewline }).compactMap(ManagedContainer.init)
        } catch {
            items = []
            if !Task.isCancelled { issue = String(localized: "Container state unconfirmed. Refresh before retrying.") }
        }
    }
}
