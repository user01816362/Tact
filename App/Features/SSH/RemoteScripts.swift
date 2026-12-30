import SwiftUI

struct RemoteScripts: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    let login: SSHLogin
    @State private var languages: [ScriptRuntime] = []
    @State private var selected = ScriptRuntime.python
    @State private var source = ""
    @State private var output = ""
    @State private var job: Task<Void, Never>?
    @State private var confirm = false

    private var connected: Bool { workspace.ssh[owner]?.id == login.id }

    var body: some View {
        Form {
            Section("Destination") {
                Text(verbatim: login.label).font(.callout.monospaced())
                Button("Detect runtimes") { submit(ScriptRuntime.discovery, detecting: true) }
                    .disabled(job != nil)
            }
            if !languages.isEmpty {
                Section {
                    Picker("Runtime", selection: $selected) {
                        ForEach(languages, id: \.self) { language in
                            Text(verbatim: language.name).tag(language)
                        }
                    }
                    TextEditor(text: $source)
                        .font(.body.monospaced()).frame(minHeight: 160)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityLabel("Script")
                    if !source.isEmpty && selected.command(source) == nil {
                        Text("Shorten the script to fit the SSH command limit.")
                    }
                    Button("Run on server", systemImage: "play") { confirm = true }
                        .disabled(selected.command(source) == nil)
                } footer: {
                    Text("The script runs with the remote account’s permissions and may appear in server logs. Keep secrets out of it.")
                }.disabled(job != nil)
            }
            if let job { Button("Stop", systemImage: "stop.fill") { job.cancel() } }
            if !output.isEmpty { Text(verbatim: output).font(.callout.monospaced()).textSelection(.enabled) }
        }
        .navigationTitle("Remote scripts")
        .disabled(!connected)
        .confirmationDialog("Run on server", isPresented: $confirm, titleVisibility: .visible) {
            Button("Run on server") {
                if let command = selected.command(source) { submit(command, detecting: false) }
            }
        } message: { Text(verbatim: login.label + " · " + selected.name) }
        .onChange(of: connected) { job?.cancel() }
        .onDisappear { job?.cancel() }
    }

    private func submit(_ command: String, detecting: Bool) {
        guard connected, job == nil else { return }
        output = ""
        if detecting { languages = [] }
        job = Task {
            defer { job = nil }
            do {
                guard connected else { return }
                let response = try await SSHCommand.run(command, login: login)
                try Task.checkCancellation()
                guard connected else { return }
                if detecting && response.status == 0 {
                    languages = ScriptRuntime.discovered(response.output)
                    if let first = languages.first { selected = first }
                    else { output = String(localized: "No supported runtime found.") }
                } else {
                    output = response.output + "\n" + String(localized: "Exit status \(response.status)")
                }
            } catch {
                output = Task.isCancelled ? String(localized: "Stopped") :
                    String(localized: "SSH failed. Check the host key, credentials, output size and connection.")
            }
        }
    }
}
