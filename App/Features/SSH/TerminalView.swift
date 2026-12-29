import SwiftUI

struct TerminalView: View {
    let login: SSHLogin
    @State private var shell = TerminalSession()
    @State private var input = ""
    @State private var columns = 80

    var body: some View {
        ScrollView {
            Text(verbatim: shell.transcript)
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .environment(\.layoutDirection, .leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .transcriptScroll()
        .navigationTitle(login.target.label)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaBar(edge: .bottom) {
            if shell.ended {
                Text(shell.failed ? "Shell connection failed" : "Disconnected").padding()
            } else if shell.ready {
                HStack {
                    Button("Interrupt", systemImage: "stop.fill") { shell.write("\u{3}") }
                    TextField("Command", text: $input)
                        .font(.body.monospaced())
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(submit)
                    Button("Send", systemImage: "arrow.up", action: submit)
                        .disabled(!valid)
                }
                .buttonStyle(.glass)
                .labelStyle(.iconOnly)
                .padding()
            } else { ProgressView("Connecting…").padding() }
        }
        .toolbar {
            Menu("Shell options", systemImage: "ellipsis") {
                Picker("Columns", selection: $columns) {
                    ForEach([40, 80, 120], id: \.self) { width in Text(width, format: .number).tag(width) }
                }
                .disabled(!shell.ready)
                Button("Disconnect", role: .destructive) { shell.disconnect() }
                    .disabled(shell.ended)
            }
        }
        .onChange(of: columns) { shell.resize(columns: columns) }
        .task { await shell.start(login) }
        .onDisappear { shell.disconnect() }
    }

    private var valid: Bool {
        input.utf8.count <= 4096 && input.rangeOfCharacter(from: .controlCharacters) == nil
    }

    private func submit() {
        guard valid && shell.ready else { return }
        if shell.write(input + "\r") { input = "" }
    }
}
