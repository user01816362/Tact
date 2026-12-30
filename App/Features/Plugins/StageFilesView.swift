import SwiftUI

struct StageFilesView: View {
    @Environment(Workspace.self) private var workspace
    let repository: GitHubRepository
    let owner: UUID
    @State private var branch = ""
    @State private var path = ""
    @State private var message = ""
    @State private var staged: GitChangeset?
    @State private var busy = false
    @State private var confirm = false
    @State private var notice: String?

    var body: some View {
        Form {
            Section {
                Text(verbatim: repository.name)
                TextField("Branch", text: $branch).disabled(staged != nil)
                if let staged {
                    Text(verbatim: staged.parent).font(.caption.monospaced()).textSelection(.enabled)
                    Button("Clear staging", role: .destructive) { self.staged = nil; notice = nil }
                } else {
                    Button("Fetch branch") { perform() }.disabled(!GitChangeset.validPath(branch))
                }
                if busy { ProgressView() }
                if let notice { Text(verbatim: notice).textSelection(.enabled) }
            }
            if let staged {
                Section {
                    TextField("Relative file path", text: $path)
                    Button("Stage workspace file") { stage() }
                        .disabled(!GitChangeset.validPath(path))
                    ForEach(staged.files.keys.sorted(), id: \.self) { key in
                        DisclosureGroup(key) {
                            Text(verbatim: staged.files[key] ?? "").font(.caption.monospaced()).textSelection(.enabled)
                            Button("Unstage", role: .destructive) { self.staged?.files[key] = nil }
                        }
                    }
                } footer: {
                    Text("Stage up to 16 UTF-8 files from this identity. Review each copy. Staged files stay in memory until you leave.")
                }
                Section {
                    TextField("Commit message", text: $message)
                    Button("Commit and push") { confirm = true }
                        .disabled(staged.files.isEmpty || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || message.utf8.count > 256)
                } footer: {
                    Text("Creates or replaces regular files with mode 100644. Existing executable permissions will be removed. Pushing can trigger workflows.")
                }
            }
        }
        .disabled(busy || workspace.repositories[owner]?.id != repository.id)
        .interactiveDismissDisabled(busy)
        .navigationTitle("Stage changes")
        .textInputAutocapitalization(.never).autocorrectionDisabled()
        .confirmationDialog("Commit and push?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Commit and push") { perform() }
        } message: {
            Text(verbatim: [repository.name, branch, message, staged?.files.keys.sorted().joined(separator: "\n") ?? ""].joined(separator: "\n"))
        }
    }

    private func stage() {
        do {
            guard let identity = workspace.data.identity(for: owner),
                  let file = WorkspacePath.resolve(path, under: workspace.folder(for: identity)),
                  try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { throw Provider.Failure.configuration }
            let handle = try FileHandle(forReadingFrom: file)
            defer { try? handle.close() }
            let bytes = try handle.read(upToCount: 65537) ?? Data()
            guard let text = String(data: bytes, encoding: .utf8) else { throw Provider.Failure.configuration }
            try staged?.stage(path, text: text)
            path = ""
            notice = nil
        } catch { notice = String(localized: "Choose a regular UTF-8 file up to 64 KiB.") }
    }

    private func perform() {
        guard !busy, workspace.repositories[owner]?.id == repository.id else { return }
        busy = true
        notice = nil
        Task {
            defer { busy = false }
            do {
                if let staged {
                    notice = try await repository.push(staged, message: message)
                    self.staged = nil
                    message = ""
                } else { staged = try await repository.fetchBranch(branch) }
            } catch Provider.Failure.changed { notice = String(localized: "Branch changed. Fetch again before publishing.") }
            catch { notice = error.localizedDescription }
        }
    }
}
