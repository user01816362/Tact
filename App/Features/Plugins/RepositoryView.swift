import SwiftUI

struct RepositoryView: View {
    @Environment(Workspace.self) private var workspace
    let owner: UUID
    @State private var name = ""
    @State private var dispatchEnabled = false
    @State private var branchCreation = false
    @State private var merging = false
    @State private var fileUpdates = false
    @State private var publishing = false
    @State private var token = ""
    @State private var feed = GitHubRepository.Feed.runs
    @State private var rows: [String] = []
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        Form {
            if let repository = workspace.repositories[owner] {
                Section {
                    Text(verbatim: repository.name)
                    if repository.publishing { Text("Publishing requires approval") }
                    Button("Disconnect", role: .destructive) {
                        workspace.repositories[owner] = nil
                        branchCreation = false
                        merging = false
                        fileUpdates = false
                        publishing = false
                        dispatchEnabled = false
                        rows = []
                        error = nil
                    }
                    .disabled(workspace.running != nil)
                }
                if repository.fileUpdates {
                    NavigationLink("Stage changes") { StageFilesView(repository: repository, owner: owner) }
                }
                NavigationLink("Compare commits") { CompareCommitsView(repository: repository) }
                if repository.dispatchEnabled {
                    NavigationLink("Run workflow") { WorkflowLauncher(owner: owner, repository: repository) }
                }
                Picker("Show", selection: $feed) {
                    ForEach(GitHubRepository.Feed.allCases, id: \.self) { choice in
                        Text(DisplayText.label(choice.title)).tag(choice)
                    }
                }
                if feed == .runs {
                    WorkflowHistory(repository: repository).id(repository.id)
                } else {
                    feedRows(repository)
                }
            } else {
                connection
            }
        }
        .navigationTitle("GitHub")
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
    }

    private func feedRows(_ repository: GitHubRepository) -> some View {
        Section {
            if loading { ProgressView() }
            else if let error { Text(error).foregroundStyle(.secondary) }
            else if rows.isEmpty { Text("No results") }
            ForEach(rows.indices, id: \.self) { index in
                Text(verbatim: rows[index]).textSelection(.enabled)
            }
        }
        .task(id: feed) { await load(repository) }
        .refreshable { await load(repository) }
    }

    private var connection: some View {
        Section {
            TextField("owner/repository", text: $name)
            Toggle("Allow issues and draft pull requests", isOn: $publishing)
            Toggle("Allow reviewed file updates", isOn: $fileUpdates)
            Toggle("Allow reviewed pull request merges", isOn: $merging)
            Toggle("Allow branch creation", isOn: $branchCreation)
            Toggle("Allow manual workflow runs", isOn: $dispatchEnabled)
            SecureField((publishing || dispatchEnabled || branchCreation || fileUpdates || merging) ? String(localized: "Repository token") : String(localized: "Read-only token (optional)"), text: $token)
            Button("Connect") {
                workspace.repositories[owner] = GitHubRepository(name: name, token: token, publishing: publishing, dispatchEnabled: dispatchEnabled, branchCreation: branchCreation, fileUpdates: fileUpdates, merging: merging)
                token = ""
            }
            .disabled(GitHubRepository(name: name, token: token, publishing: publishing, dispatchEnabled: dispatchEnabled, branchCreation: branchCreation, fileUpdates: fileUpdates, merging: merging) == nil || workspace.running != nil)
        } footer: {
            Text("Use a token scoped to one repository for private access. It stays in memory. Grant Read GitHub repository separately to share results with the model.")
        }
    }

    private func load(_ repository: GitHubRepository) async {
        loading = true
        error = nil
        rows = []
        do {
            let result = try await repository.load(feed)
            try Task.checkCancellation()
            rows = result
        } catch {
            if Task.isCancelled { return }
            self.error = error.localizedDescription
        }
        loading = false
    }
}
