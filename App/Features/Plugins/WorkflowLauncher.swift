import SwiftUI

struct WorkflowLauncher: View {
    let repository: GitHubRepository
    @State private var workflows: [WorkflowReport.Workflow] = []
    @State private var selection: Int?
    @State private var ref = ""
    @State private var confirming = false
    @State private var working = false
    @State private var error: String?
    @State private var run: Int?

    var body: some View {
        Form {
            Section {
                Text(verbatim: repository.name)
                Picker("Workflow", selection: $selection) {
                    Text("Choose workflow").tag(nil as Int?)
                    ForEach(workflows) { item in Text(verbatim: item.path).tag(Optional(item.id)) }
                }
                TextField("Branch or tag", text: $ref)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
            } footer: {
                Text("Choose a trusted workflow that accepts manual runs with default inputs. It can use repository secrets, publish releases and incur charges.")
            }
            .disabled(working)
            if let selected = workflows.first(where: { $0.id == selection }) {
                Button("Run workflow") { confirming = true }
                    .disabled(working || ref.isEmpty)
                    .confirmationDialog("Run workflow?", isPresented: $confirming, titleVisibility: .visible) {
                        Button("Run workflow") { dispatch(selected.id, reference: ref) }
                    } message: {
                        Text(verbatim: [repository.name, selected.path, ref].joined(separator: "\n"))
                    }
            }
            if working { ProgressView() }
            if let error { Text(error) }
            if let run, let url = URL(string: "https://github.com/\(repository.name)/actions/runs/\(run)") {
                LabeledContent("Run ID", value: String(run))
                Link("Open on GitHub", destination: url)
            }
        }
        .navigationTitle("GitHub Actions")
        .task {
            working = true
            defer { working = false }
            do {
                let list = try await repository.report(.workflows, as: WorkflowReport.Workflows.self)
                workflows = list.workflows.filter { $0.state == "active" }
                if workflows.isEmpty { error = String(localized: "No results") }
            } catch { self.error = error.localizedDescription }
        }
    }

    private func dispatch(_ id: Int, reference: String) {
        guard !working else { return }
        working = true
        run = nil
        error = nil
        Task {
            defer { working = false }
            do {
                let request = try repository.dispatchRequest(id, ref: reference)
                run = try await NetworkClient.createdNumber(request, status: 200, key: "workflow_run_id")
            } catch {
                self.error = String(localized: "Run unconfirmed. Check GitHub Actions before retrying.")
            }
        }
    }
}
