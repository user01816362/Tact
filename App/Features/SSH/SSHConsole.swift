import SwiftUI
import NIOSSH

struct SSHConsole: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var host = ""
    @State private var port = "22"
    @State private var username = ""
    @State private var password = ""
    @State private var publicKey = ""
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
                        output = ""
                    }
                    .disabled(job != nil || workspace.running != nil)
                } footer: {
                    Text("Each command starts a new shell. Git and gh use the server’s installation and credentials.")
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
                Section {
                    TextField("Host", text: $host).keyboardType(.URL)
                    TextField("Port", text: $port).keyboardType(.numberPad)
                    TextField("Username", text: $username).textContentType(.username)
                    SecureField("Password", text: $password).textContentType(.password)
                    TextField("OpenSSH host public key", text: $publicKey, axis: .vertical).lineLimit(1...4)
                    Button("Use for this session") { configure() }
                        .disabled(host.isEmpty || username.isEmpty || password.isEmpty || publicKey.isEmpty || workspace.running != nil)
                } footer: {
                    Text("Get the host public key from your server administrator. Tact verifies it on every connection. Login details stay in memory for this identity. Enable SSH in Tool access separately to let a private chat run commands.")
                }
            }
            if let failure { Text(failure).foregroundStyle(.red) }
        }
        .navigationTitle("SSH console")
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onDisappear { job?.cancel() }
    }

    private func configure() {
        guard let number = Int(port), (1...65535).contains(number),
              host.rangeOfCharacter(from: .whitespacesAndNewlines) == nil, !host.contains("/"),
              let key = try? NIOSSHPublicKey(openSSHPublicKey: publicKey.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            failure = String(localized: "Check the host, port and OpenSSH public key.")
            return
        }
        workspace.ssh[owner.id] = SSHLogin(host: host, port: number, user: username, password: password, key: key)
        password = ""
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
