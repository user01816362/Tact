import SwiftUI

struct ContainerPicker: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let owner: UUID
    let login: SSHLogin
    @State private var containers: [RemoteContainer] = []
    @State private var offline = true
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        List {
            Section {
                Toggle("Require network mode none", isOn: $offline)
                Button("Find running containers") { loading = true }
                    .disabled(loading || workspace.running != nil)
                if loading { ProgressView() }
                if let error { Text(error) }
            } footer: {
                Text("Reads Docker metadata through SSH. Choosing a container replaces this connection. Start a new chat to use it.")
            }
            ForEach(containers) { item in
                Button {
                    guard workspace.running == nil, workspace.ssh[owner]?.id == login.id,
                          let shell = RemoteShell.docker(id: item.id, offline: offline) else { return }
                    workspace.ssh[owner] = SSHLogin(shell: shell, target: login.target, jump: login.jump)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: item.name).font(.headline)
                        Text(verbatim: item.image)
                        Text(verbatim: String(item.id.prefix(12)) + " · " + item.networks)
                            .font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                }
                .disabled(loading || workspace.running != nil || (offline && item.networks != "none"))
            }
        }
        .navigationTitle("Docker containers")
        .task(id: loading) {
            guard loading, case .host = login.shell, workspace.ssh[owner]?.id == login.id else { return }
            defer { loading = false }
            containers = []
            error = nil
            do {
                let response = try await SSHCommand.run(RemoteContainer.listing, login: login)
                try Task.checkCancellation()
                guard response.status == 0 else { throw SSHFailure.invalid }
                containers = RemoteContainer.parse(response.output)
                if containers.isEmpty { error = String(localized: "No results") }
            } catch {
                if !Task.isCancelled { self.error = String(localized: "Check SSH and Docker access.") }
            }
        }
    }
}
