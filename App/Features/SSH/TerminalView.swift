import SwiftUI

struct TerminalView: View {
    @Bindable var shell: TerminalSession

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
        .navigationTitle(shell.name)
        .navigationSubtitle(shell.destination)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaBar(edge: .bottom) {
            if shell.ended {
                Text(shell.failed ? "Shell connection failed" : "Disconnected").padding()
            } else if shell.ready {
                HStack {
                    Button("Interrupt", systemImage: "stop.fill") { shell.write("\u{3}") }
                    TextField("Command", text: $shell.input)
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
                Picker("Columns", selection: $shell.columns) {
                    ForEach([40, 80, 120], id: \.self) { width in Text(width, format: .number).tag(width) }
                }
                .disabled(!shell.ready)
                Button(shell.persistent ? String(localized: "Detach") : String(localized: "Disconnect"), role: .destructive) { shell.disconnect() }
                    .disabled(shell.ended)
            }
        }
        .onChange(of: shell.columns) { shell.resize(columns: shell.columns) }
    }

    private var valid: Bool {
        shell.input.utf8.count <= 4096 && shell.input.rangeOfCharacter(from: .controlCharacters) == nil
    }

    private func submit() {
        guard valid && shell.ready else { return }
        if shell.write(shell.input + "\r") { shell.input = "" }
    }
}
