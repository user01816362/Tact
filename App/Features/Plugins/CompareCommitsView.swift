import SwiftUI

struct CompareCommitsView: View {
    let repository: GitHubRepository
    @State private var base = ""
    @State private var head = ""
    @State private var changes: RepositoryChanges?
    @State private var request: UUID?
    @State private var issue: String?

    var body: some View {
        Form {
            Section {
                TextField("Base commit SHA", text: $base)
                TextField("Head commit SHA", text: $head)
                Button("Compare commits") { request = UUID() }
                    .disabled(request != nil || (try? repository.comparisonRequest(base: base, head: head)) == nil)
                if request != nil { ProgressView() }
                if let issue { Text(verbatim: issue) }
            } footer: {
                Text("Use full commit IDs. GitHub returns up to 300 files and may omit patches.")
            }
            if let changes {
                Section("Files") {
                    if changes.files.isEmpty { Text("No results") }
                    ForEach(changes.files.indices, id: \.self) { index in
                        let file = changes.files[index]
                        DisclosureGroup {
                            Text(verbatim: file.patch ?? String(localized: "Patch unavailable"))
                                .font(.footnote.monospaced()).textSelection(.enabled)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(verbatim: file.filename)
                                Text(verbatim: "\(file.status)  +\(file.additions)  −\(file.deletions)")
                                    .foregroundStyle(.secondary).font(.caption.monospacedDigit())
                            }
                        }
                    }
                }
            }
        }
        .autocorrectionDisabled().textInputAutocapitalization(.never)
        .navigationTitle("Compare commits")
        .onChange(of: [base, head]) { request = nil; changes = nil; issue = nil }
        .task(id: request) {
            guard let id = request else { return }
            issue = nil
            changes = nil
            do {
                let result = try await repository.compare(base: base, head: head)
                guard id == request, !Task.isCancelled else { return }
                changes = result
            } catch {
                guard id == request, !Task.isCancelled else { return }
                issue = error.localizedDescription
            }
            request = nil
        }
    }
}
