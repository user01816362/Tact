import SwiftUI

struct TerminalSessions: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    let login: SSHLogin
    @Binding var selection: UUID?
    @State private var name = ""
    @State private var persistent = false
    @State private var remote: [String] = []
    @State private var loading = false
    @State private var message: String?

    private var sessions: [TerminalSession] {
        workspace.terminals.filter { $0.owner == owner && $0.loginID == login.id }
    }

    var body: some View {
        Section("Terminals") {
            ForEach(sessions) { session in TerminalLink(shell: session) }
            TextField("Session name", text: $name)
            Toggle("Keep running on server", isOn: $persistent)
            Button("New terminal", systemImage: "plus") {
                open(name, persistent: persistent, create: true)
                name = ""
            }
            .disabled(!DetachedShell.valid(name) || sessions.contains {
                !$0.ended && $0.name == name && $0.persistent == persistent
            })
        }
        Section {
            Button("Find server sessions", systemImage: "arrow.clockwise") { loading = true }
                .disabled(loading)
            if loading { ProgressView() }
            if let message { Text(message) }
            ForEach(remote, id: \.self) { item in
                Button { open(item, persistent: true, create: false) } label: {
                    Label(item, systemImage: "terminal")
                }
            }
        } footer: {
            Text("Use 1–32 letters A–Z, digits, underscores or hyphens. Start with a letter or digit. Server sessions need dtach. Type exit to end the remote shell. Input is visible.")
        }
        .task(id: loading) {
            guard loading else { return }
            defer { loading = false }
            remote = []
            message = nil
            do {
                let command = DetachedShell(profile: workspace.profile, owner: owner).listing
                let response = try await SSHCommand.run(command, login: login)
                try Task.checkCancellation()
                guard workspace.ssh[owner]?.id == login.id else { return }
                guard response.status == 0 else { throw SSHFailure.invalid }
                remote = DetachedShell.names(response.output)
                if remote.isEmpty { message = String(localized: "No server sessions") }
            } catch {
                if !Task.isCancelled { message = String(localized: "Check the SSH connection and dtach installation.") }
            }
        }
    }

    private func open(_ name: String, persistent: Bool, create: Bool) {
        selection = workspace.openTerminal(owner: owner, login: login, name: name,
                                           persistent: persistent, create: create)?.id
    }
}

struct TerminalLink: View {
    @Environment(Workspace.self) private var workspace
    let shell: TerminalSession

    var body: some View {
        NavigationLink {
            TerminalView(shell: shell)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Label(shell.name, systemImage: shell.persistent ? "server.rack" : "terminal")
                if let agent = workspace.data.participants.first(where: { $0.id == shell.owner }) {
                    Text(verbatim: agent.name + " · " + shell.destination)
                        .font(.caption).foregroundStyle(.secondary)
                }
                if shell.failed { Text("Shell connection failed") }
                else if shell.ended { Text("Disconnected") }
                else if !shell.ready { Text("Connecting…") }
            }
        }
        .swipeActions(allowsFullSwipe: false) {
            Button(role: .destructive) { workspace.closeTerminal(shell) } label: {
                if shell.ended { Text("Remove") }
                else if shell.persistent { Text("Detach") }
                else { Text("Disconnect") }
            }
        }
    }
}
