import SwiftUI

struct GitRemoteSection: View {
    let repository: OfflineRepository
    let persist: (OfflineRepository) -> Bool
    @Binding var busy: Bool
    @State private var address = ""
    @State private var name = "main"
    @State private var token = ""
    @State private var pushing = false
    @State private var failure = false
    @State private var completed = false
    @State private var operation: Task<Void, Never>?

    private var remote: GitHTTPS? { GitHTTPS(repository.origin ?? address, token: token) }

    var body: some View {
        Section {
            if let origin = repository.origin {
                Text(verbatim: origin).textSelection(.enabled)
            } else {
                TextField("HTTPS repository URL ending in .git", text: $address)
                    .keyboardType(.URL).textContentType(.URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            }
            TextField("Remote branch", text: $name)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            SecureField("Access token (optional)", text: $token)
            Button(repository.history.isEmpty ? String(localized: "Clone branch") : String(localized: "Fetch branch")) { start(push: false) }
                .disabled(remote == nil || !OfflineRepository.validBranch(name) || name.count > 54 ||
                          name.lowercased().hasPrefix("remote_") || !repository.clean)
            if let tip = repository.heads["remote_" + repository.branch] {
                Button("Push current branch") { pushing = true }
                    .disabled(repository.history.last == tip || !repository.clean || name != repository.branch)
            }
            if busy { ProgressView() }
            if failure { Text("Transfer unconfirmed. Check the branch, token and repository limits before retrying.") }
            if completed { Text("Transfer complete") }
        } header: {
            Text("Remote repository")
        } footer: {
            Text("For small HTTPS repositories with regular files. Fetch updates a remote_ branch. Merge it to update local history. Tokens stay in memory.")
        }
        .onAppear { name = repository.branch }
        .onChange(of: repository.branch) { name = repository.branch }
        .onChange(of: address) { token = ""; completed = false }
        .onDisappear { operation?.cancel(); token = "" }
        .confirmationDialog("Push current branch", isPresented: $pushing, titleVisibility: .visible) {
            Button("Push current branch") { start(push: true) }
        } message: {
            Text(verbatim: (repository.origin ?? "") + "\n" + repository.branch + "\n" +
                 String(localized: "This sends all reachable commits, including earlier versions of files."))
        }
    }

    private func start(push: Bool) {
        guard !busy, let remote else { return }
        failure = false
        completed = false
        busy = true
        let branch = name
        operation = Task {
            defer { busy = false; operation = nil }
            do {
                var updated = repository
                if push {
                    let id = try await remote.push(repository)
                    updated.branches?["remote_" + repository.branch] = id
                } else { updated = try await remote.fetch(branch, into: repository) }
                try Task.checkCancellation()
                completed = persist(updated)
                failure = !completed
            } catch { failure = true }
        }
    }
}
