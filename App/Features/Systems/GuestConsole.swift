import SwiftUI
import UniformTypeIdentifiers

struct GuestConsole: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.scenePhase) private var phase
    var owner: Identity? = nil
    @State private var machine: GuestMachine?
    @State private var running = false
    @State private var halted = false
    @State private var installed = false
    @State private var saved = false
    @State private var busy = false
    @State private var importing = false
    @State private var removing = false
    @State private var output = ""
    @State private var command = ""
    @State private var failure: String?
    @State private var cycles: UInt64 = 0

    private var directory: URL { workspace.root.appending(path: "Guests/" + (owner?.id.uuidString ?? "Personal")) }
    private var kernel: URL { directory.appending(path: "Image") }
    private var snapshot: URL { directory.appending(path: "Snapshot") }

    var body: some View {
        List {
            Section {
                if installed {
                    Button(machine == nil ? String(localized: "Boot") : String(localized: "Restart")) { start(resume: false) }
                    if saved { Button("Restore snapshot") { start(resume: true) } }
                    if let machine, !halted {
                        Button(running ? String(localized: "Pause") : String(localized: "Resume")) { running.toggle() }
                        Button("Save snapshot") {
                            running = false
                            perform { try await machine.snapshot(snapshot) }
                        }
                    }
                    Button("Remove guest", role: .destructive) { removing = true }
                } else {
                    Button("Import kernel image") { importing = true }
                    ForEach((workspace.data.sources ?? []).filter { !$0.catalog && $0.valid }) { source in
                        Button {
                            perform { try await download(source) }
                        } label: {
                            Label(source.name, systemImage: "arrow.down.circle")
                        }
                    }
                }
                if busy { ProgressView() }
                if let failure { Text(verbatim: failure) }
            } header: {
                Text("RV32IMA · 64 MiB")
            } footer: {
                Text("Experimental. Use a raw RV32IMA no-MMU Linux Image with built-in initramfs. No host files or network. Save before leaving this screen.")
            }
            if let machine {
                Section {
                    LabeledContent("Instructions", value: cycles.formatted())
                    if halted { Text("Guest stopped") }
                    ScrollView {
                        Text(verbatim: output).frame(maxWidth: .infinity, alignment: .leading)
                            .font(.caption.monospaced()).textSelection(.enabled)
                    }.frame(height: 260).defaultScrollAnchor(.bottom)
                    HStack {
                        TextField("Serial input", text: $command)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .onSubmit { send(machine) }
                        Button("Send", systemImage: "arrow.up.circle") { send(machine) }.labelStyle(.iconOnly)
                    }.disabled(!running)
                }
            }
        }
        .disabled(busy)
        .navigationTitle("Local Linux")
        .onAppear { refresh() }
        .onDisappear { running = false }
        .onChange(of: phase) { if phase != .active { running = false } }
        .task(id: running) {
            guard running, let machine else { return }
            while !Task.isCancelled && running && phase == .active {
                let frame = await machine.step()
                guard !Task.isCancelled, machine === self.machine else { return }
                cycles = frame.counter
                if !frame.output.isEmpty {
                    output = String((output + String(decoding: frame.output, as: UTF8.self)).suffix(16000))
                }
                if frame.halted {
                    running = false
                    halted = true
                    if frame.reboot { start(resume: false) }
                    return
                }
                do { try await Task.sleep(for: .milliseconds(2)) } catch { return }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
            if case .success(let url) = result { perform { try await GuestInstall.copy(url, to: kernel, scoped: true) } }
        }
        .confirmationDialog("Remove guest and snapshot?", isPresented: $removing) {
            Button("Remove guest", role: .destructive) {
                running = false
                machine = nil
                perform { try FileManager.default.removeItem(at: directory) }
            }
        } message: {
            Text("This removes the kernel and all snapshots for this guest, including chat snapshots.")
        }
    }

    private func refresh() {
        installed = FileManager.default.fileExists(atPath: kernel.path)
        saved = FileManager.default.fileExists(atPath: snapshot.path)
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        failure = nil
        Task {
            defer { busy = false; refresh() }
            do { try await action(); workspace.filesRevision += 1 }
            catch { failure = error.localizedDescription }
        }
    }

    private func download(_ source: ImageSource) async throws {
        guard let image = try await source.fetch().first else { throw URLError(.badURL) }
        let temp = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        try await image.download(to: temp, isolated: true)
        try await GuestInstall.copy(temp.appending(path: image.id + ".img"), to: kernel, scoped: false, digest: image.id)
    }

    private func start(resume: Bool) {
        running = false
        perform {
            let guest = GuestMachine()
            try await guest.start(kernel, resume: resume ? snapshot : nil)
            machine = guest
            output = ""
            cycles = 0
            halted = false
            running = true
        }
    }

    private func send(_ guest: GuestMachine) {
        let text = command
        command = ""
        Task { await guest.send(text) }
    }
}
