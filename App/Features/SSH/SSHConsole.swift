import SwiftUI
import NIOSSH

struct SSHConsole: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var shell = RemoteShellDraft()
    @State private var target = SSHAccountDraft()
    @State private var jump = SSHAccountDraft()
    @State private var useJump = false
    @State private var selection: UUID?
    @State private var command = ""
    @State private var output = ""
    @State private var failure: String?
    @State private var job: Task<Void, Never>?

    var body: some View {
        Form {
            if let login = workspace.ssh[owner.id] {
                Section {
                    Text(verbatim: login.label).font(.body.monospaced())
                    Button("Forget login", role: .destructive) {
                        workspace.ssh[owner.id] = nil
                        command = ""
                        failure = nil
                        output = ""
                    }
                    .disabled(job != nil || workspace.running != nil)
                } footer: {
                    Text("Each command starts a new shell. Git and gh use the server’s installation and credentials.")
                }
                NavigationLink("Remote scripts") {
                    RemoteScripts(owner: owner.id, login: login)
                }.disabled(job != nil || workspace.running != nil)
                if case .host = login.shell {
                    Section {
                        NavigationLink("Host jobs") { HostJobs(owner: owner, login: login).id(login.id) }
                        NavigationLink("Managed containers") { ManagedContainers(owner: owner.id, login: login) }
                            .disabled(job != nil || workspace.running != nil)
                        NavigationLink("Docker containers") { ContainerPicker(owner: owner.id, login: login) }
                            .disabled(job != nil || workspace.running != nil)
                    }
                    TerminalSessions(owner: owner.id, login: login, selection: $selection)
                        .id(login.id)
                }
                Section {
                    TextField("Command", text: $command, axis: .vertical)
                        .font(.body.monospaced())
                    if job == nil {
                        Button("Run command", systemImage: "play") { run(login) }
                            .disabled(command.isEmpty || workspace.running != nil)
                    } else {
                        Button("Stop", systemImage: "stop.fill") { job?.cancel() }
                    }
                    if !output.isEmpty {
                        Text(verbatim: output).font(.callout.monospaced()).textSelection(.enabled)
                    }
                } footer: {
                    Text("Output is limited to 64 KiB. Closing the connection may leave a remote process running.")
                }
            } else {
                Section("Destination") { SSHAccountFields(draft: $target) }
                RemoteShellFields(draft: $shell)
                Section {
                    Toggle("Use SSH jump host", isOn: $useJump)
                    if useJump { SSHAccountFields(draft: $jump) }
                }
                Section {
                    Button("Use for this session") { configure() }
                        .disabled(workspace.running != nil)
                } footer: {
                    Text("Get the host public key from your server administrator. Tact verifies it on every connection. Login details stay in memory for this identity. Enable SSH in Tool access separately to let a private chat run commands.")
                }
            }
            if let failure { Text(failure).foregroundStyle(.red) }
        }
        .navigationTitle("SSH console")
        .navigationDestination(item: $selection) { id in
            if let shell = workspace.terminals.first(where: { $0.id == id && $0.owner == owner.id }) {
                TerminalView(shell: shell)
            }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onChange(of: workspace.ssh[owner.id]?.id) {
            command = ""
            output = ""
            failure = nil
        }
        .onDisappear { job?.cancel() }
    }

    private func configure() {
        guard let environment = shell.shell else {
            failure = String(localized: "Enter the full 64-character container ID.")
            return
        }
        let gateway = useJump ? jump.account : nil
        guard let account = target.account, !useJump || gateway != nil else {
            failure = String(localized: "Check the host, port and OpenSSH public key.")
            return
        }
        workspace.ssh[owner.id] = SSHLogin(shell: environment, target: account, jump: gateway)
        target.password = ""
        jump.password = ""
        failure = nil
    }

    private func run(_ login: SSHLogin) {
        let input = command
        failure = nil
        output = ""
        job = Task {
            defer { job = nil }
            do {
                let response = try await SSHCommand.run(input, login: login)
                try Task.checkCancellation()
                output = response.output + "\n" + String(localized: "Exit status \(response.status)")
            } catch {
                failure = Task.isCancelled ? String(localized: "Stopped") :
                    String(localized: "SSH failed. Check the host key, credentials, output size and connection.")
            }
        }
    }
}
