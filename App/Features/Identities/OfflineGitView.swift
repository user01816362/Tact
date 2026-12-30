import SwiftUI
import UniformTypeIdentifiers

private struct BundleDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    let data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct OfflineGitView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var repository = OfflineRepository()
    @State private var branchName = ""
    @State private var path = ""
    @State private var message = ""
    @State private var document: BundleDocument?
    @State private var exporting = false
    @State private var checkout: String?
    @State private var busy = false
    @State private var ready = false
    @State private var errorText: String?

    private var file: URL { workspace.root.appending(path: "GitHistory/" + owner.id.uuidString + ".json") }

    var body: some View {
        Form {
            if let errorText { Text(verbatim: errorText).foregroundStyle(.secondary) }
            if repository.history.isEmpty || repository.origin != nil {
                GitRemoteSection(repository: repository, persist: { updated in
                    save { $0 = updated }
                    return errorText == nil
                }, busy: $busy)
            }
            if !repository.history.isEmpty {
                branchControls
                Button("Check out to a new workspace folder") {
                    busy = true
                    checkout = nil
                    errorText = nil
                    Task {
                        defer { busy = false }
                        do {
                            let budget = workspace.data.budgets?[owner.id] ?? RunBudget()
                            checkout = try await repository.checkout(in: workspace.folder(for: owner), budget: budget)
                            workspace.filesRevision += 1
                        } catch { errorText = error.localizedDescription }
                    }
                }.disabled(!repository.clean)
                if let checkout {
                    Text(verbatim: checkout).textSelection(.enabled)
                }
                NavigationLink("Tracked files") {
                    GitFiles(repository: repository) { name, bytes in
                        save { $0.stage(name, content: bytes) }
                        return errorText == nil
                    }
                }
            }
            Section {
                TextField("Relative file path", text: $path)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Stage workspace file") {
                    do {
                        guard let url = WorkspacePath.resolve(path, under: workspace.folder(for: owner)),
                              try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
                        else { throw CocoaError(.fileReadInvalidFileName) }
                        let handle = try FileHandle(forReadingFrom: url)
                        defer { try? handle.close() }
                        let data = try handle.read(upToCount: 1048577) ?? Data()
                        guard data.count <= 1048576 else { throw CocoaError(.fileReadTooLarge) }
                        save { $0.stage(path, content: data) }
                        if errorText == nil { path = "" }
                    } catch { errorText = error.localizedDescription }
                }.disabled(path.isEmpty)
                ForEach(repository.staged.keys.sorted(), id: \.self) { name in
                    LabeledContent(name, value: (repository.staged[name]?.count ?? 0).formatted())
                        .swipeActions { Button("Unstage") { save { $0.staged[name] = nil } } }
                }
                ForEach((repository.removed ?? []).sorted(), id: \.self) { name in
                    Label(name, systemImage: "trash")
                        .swipeActions { Button("Unstage") { save { _ = $0.removed?.remove(name) } } }
                }
                TextField("Commit message", text: $message)
                Button("Commit offline") {
                    save { try $0.commit(message) }
                    if errorText == nil { message = "" }
                }.disabled(repository.clean || message.isEmpty || message.utf8.count > 512)
            } footer: {
                Text("Stage regular files up to 1 MiB each. Check earlier revisions for secrets before exporting or pushing.")
            }
            Section("History") {
                Button("Export Git bundle") {
                    Task {
                        do {
                            document = BundleDocument(try await repository.bundle())
                            exporting = true
                        } catch { errorText = error.localizedDescription }
                    }
                }.disabled(repository.history.isEmpty)
                ForEach(repository.history.reversed(), id: \.self) { id in
                    VStack(alignment: .leading) {
                        if let object = repository.objects[id] {
                            Text(verbatim: String(decoding: object.bytes, as: UTF8.self).components(separatedBy: "\n\n").dropFirst().joined(separator: "\n\n"))
                        }
                        Text(verbatim: id).font(.caption.monospaced()).textSelection(.enabled)
                    }
                }
            }
        }
        .disabled(!ready || busy)
        .navigationTitle("Offline Git")
        .task {
            do {
                if FileManager.default.fileExists(atPath: file.path) {
                    repository = try JSONDecoder().decode(OfflineRepository.self, from: Data(contentsOf: file))
                }
                ready = true
            } catch { errorText = error.localizedDescription }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .data, defaultFilename: repository.branch + ".bundle") { result in
            if case .failure(let error) = result { errorText = error.localizedDescription }
            document = nil
        }
    }

    private var branchControls: some View {
        Section {
            LabeledContent("Current branch", value: repository.branch)
            TextField("New branch name", text: $branchName)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Create and switch") {
                save { try $0.select(branchName, create: true) }
                if errorText == nil { branchName = "" }
            }.disabled(!OfflineRepository.validBranch(branchName))
            ForEach(repository.heads.keys.sorted().filter { $0 != repository.branch }, id: \.self) { name in
                Menu {
                    if !name.hasPrefix("remote_") {
                        Button("Switch branch") { save { try $0.select(name) } }
                    }
                    Button("Merge into current branch") { save { try $0.integrate(name, rebase: false) } }
                    Button("Rebase current branch onto this branch", role: .destructive) {
                        save { try $0.integrate(name, rebase: true) }
                    }
                } label: {
                    LabeledContent(name, value: String(repository.heads[name]?.prefix(8) ?? ""))
                }
            }
        } footer: {
            Text("Branch actions update Git history only. Workspace files stay in place. Commit or unstage files first.")
        }.disabled(!repository.clean)
    }

    private func save(_ change: (inout OfflineRepository) throws -> Void) {
        do {
            var next = repository
            try change(&next)
            guard next.staged.values.reduce(0, { $0 + $1.count }) <= 4194304 else { throw CocoaError(.fileWriteOutOfSpace) }
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtection])
            repository = next
            workspace.filesRevision += 1
            errorText = nil
        } catch { errorText = error.localizedDescription }
    }
}
