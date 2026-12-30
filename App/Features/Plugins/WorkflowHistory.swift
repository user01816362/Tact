import SwiftUI

struct WorkflowHistory: View {
    let repository: GitHubRepository

    var body: some View {
        WorkflowSection(repository: repository, query: .runs) { (result: WorkflowReport.Runs) in
            ForEach(result.workflow_runs) { run in
                NavigationLink {
                    WorkflowDetails(repository: repository, run: run)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: run.display_title ?? run.name ?? String(run.id))
                            .lineLimit(2)
                        Text(verbatim: "#\(run.run_number) · \(run.conclusion ?? run.status) · \(run.head_sha.prefix(10))")
                            .font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                }
            }
            if result.workflow_runs.isEmpty { Text("No results") }
        }
    }
}

struct WorkflowDetails: View {
    let repository: GitHubRepository
    let run: WorkflowReport.Run

    var body: some View {
        List {
            Section {
                LabeledContent("Status", value: run.conclusion ?? run.status)
                LabeledContent("Run ID", value: String(run.id))
                Text(verbatim: run.head_sha).font(.caption.monospaced()).textSelection(.enabled)
                if let url = URL(string: "https://github.com/\(repository.name)/actions/runs/\(run.id)") {
                    Link("Open on GitHub", destination: url)
                }
            }
            WorkflowSection(repository: repository, query: .jobs(run.id)) { (result: WorkflowReport.Jobs) in
                ForEach(result.jobs) { job in
                    if let check = job.check {
                        NavigationLink {
                            List {
                                WorkflowSection(repository: repository, query: .annotations(check)) { (notes: [WorkflowReport.Annotation]) in
                                    ForEach(notes.indices, id: \.self) { index in
                                        Text(verbatim: notes[index].summary).font(.callout.monospaced()).textSelection(.enabled)
                                    }
                                    if notes.isEmpty { Text("No annotations") }
                                }
                            }
                            .navigationTitle(job.name)
                        } label: { Text(verbatim: job.summary) }
                    } else { Text(verbatim: job.summary) }
                }
            }
            WorkflowSection(repository: repository, query: .artifacts(run.id)) { (result: WorkflowReport.Artifacts) in
                ForEach(result.artifacts) { artifact in
                    VStack(alignment: .leading) {
                        Text(verbatim: artifact.name)
                        Text(artifact.size_in_bytes, format: .byteCount(style: .file))
                        if artifact.expired { Text("Expired") }
                        if let digest = artifact.digest {
                            Text(verbatim: digest).font(.caption.monospaced()).textSelection(.enabled)
                        }
                    }
                }
                if result.artifacts.isEmpty { Text("No artifacts") }
            }
        }
        .navigationTitle(run.name ?? String(run.id))
    }
}

private struct WorkflowSection<Value: Decodable & Sendable, Rows: View>: View {
    let repository: GitHubRepository
    let query: WorkflowReport.Query
    @ViewBuilder let rows: (Value) -> Rows
    private var heading: LocalizedStringKey {
        switch query {
        case .workflows: "Workflow"
        case .runs: "Workflow runs"
        case .jobs: "Jobs"
        case .annotations: "Annotations"
        case .artifacts: "Artifacts"
        }
    }

    @State private var result: Value?
    @State private var error: String?
    @State private var revision = UUID()

    var body: some View {
        Section {
            if let result { rows(result) }
            else if let error { Text(error).foregroundStyle(.secondary) }
            else { ProgressView() }
            Button("Refresh", systemImage: "arrow.clockwise") { revision = UUID() }
        } header: {
            Text(heading)
        } footer: {
            Text("Showing up to 20 entries.")
        }
        .task(id: revision) {
            result = nil
            error = nil
            do {
                let value = try await repository.report(query, as: Value.self)
                try Task.checkCancellation()
                result = value
            } catch {
                if !Task.isCancelled { self.error = Workspace.failureMessage(error) }
            }
        }
    }
}
