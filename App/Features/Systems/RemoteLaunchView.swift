import SwiftUI

struct RemoteLaunchView: View {
    @Environment(Workspace.self) private var workspace
    let source: RegistryImageSource
    let tag: String
    let installOnly: Bool
    @State private var selection: Candidate?
    @State private var busy = false
    @State private var result: String?

    private struct Candidate: Identifiable {
        let id: UUID
        let login: SSHLogin
        let plan: ContainerLaunch
    }

    var body: some View {
        List {
            Section {
                Text(verbatim: source.reference + ":" + tag)
                if installOnly {
                    Text("Docker downloads the selected tag directly on the host. No container starts. The server chooses its compatible architecture.")
                } else {
                    Text("The server pulls this tag and runs a Linux container without network access. It needs Docker, /bin/sh and sleep. The container stays on the server until you remove it.")
                    Text("Limit: 1 CPU, 512 MB of memory and 128 processes.")
                }
            }
            Section("Choose SSH host") {
                ForEach(workspace.data.participants) { agent in
                    if let login = workspace.ssh[agent.id], case .host = login.shell {
                        Button {
                            let registry = source.registry == .dockerHub ? "docker.io" : "ghcr.io"
                            if let plan = ContainerLaunch(registry: registry, repository: source.repository, tag: tag) {
                                selection = Candidate(id: agent.id, login: login, plan: plan)
                            } else { result = String(localized: "Invalid image reference") }
                        } label: {
                            LabeledContent(agent.name, value: login.label)
                        }
                        .disabled(busy || workspace.running != nil)
                    }
                }
                Text("Connect a host in the agent or bot SSH console first.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if busy { ProgressView(installOnly ? String(localized: "Installing image") : String(localized: "Starting container")) }
            if let result { Text(verbatim: result).textSelection(.enabled) }
        }
        .navigationTitle(installOnly ? String(localized: "Install on server") : String(localized: "Run on server"))
        .confirmationDialog(installOnly ? String(localized: "Install image?") : String(localized: "Start container?"), isPresented: Binding(
            get: { selection != nil }, set: { if !$0 { selection = nil } }
        ), titleVisibility: .visible, presenting: selection) { item in
            Button(installOnly ? String(localized: "Install") : String(localized: "Start container")) { launch(item) }
        } message: { item in
            Text(verbatim: [item.login.label, item.plan.image, installOnly ? nil : item.plan.name].compactMap { $0 }.joined(separator: "\n"))
        }
    }

    private func launch(_ item: Candidate) {
        guard !busy, workspace.running == nil, workspace.ssh[item.id]?.id == item.login.id else { return }
        busy = true
        result = installOnly ? item.plan.image : item.plan.name
        Task {
            defer { busy = false }
            do {
                let reply = try await SSHCommand.run(installOnly ? item.plan.installCommand : item.plan.command(profile: workspace.profile, owner: item.id), login: item.login)
                let id = reply.output.split(whereSeparator: { $0.isNewline }).last.map(String.init) ?? ""
                if installOnly {
                    guard reply.status == 0, id.wholeMatch(of: #/sha256:[0-9a-f]{64}/#) != nil else { throw SSHFailure.invalid }
                    result = String(localized: "Installed on server") + "\n" + item.plan.image + "\n" + id
                    return
                }
                guard reply.status == 0, RemoteShell.docker(id: id, offline: true) != nil else { throw SSHFailure.invalid }
                result = item.plan.name + "\n" + id
            } catch {
                if installOnly {
                    result = String(localized: "Installation unconfirmed. Check Docker images on the server.")
                    return
                }
                result = item.plan.name + "\n" + String(localized: "Launch unconfirmed. Check Docker containers before retrying.")
            }
        }
    }
}
