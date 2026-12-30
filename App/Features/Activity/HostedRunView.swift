import SwiftUI

struct HostedRunView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.scenePhase) private var phase
    let owner: UUID
    let name: String
    let runID: Int
    @State private var run: WorkflowReport.Run?
    @State private var failure: String?
    @State private var revision = UUID()

    private var connection: GitHubRepository? {
        guard let repository = workspace.repositories[owner], repository.name == name else { return nil }
        return repository
    }

    var body: some View {
        Group {
            if let connection, let run {
                WorkflowDetails(repository: connection, run: run)
                    .id(run.status + (run.conclusion ?? ""))
            } else if let failure {
                ContentUnavailableView(failure, systemImage: "exclamationmark.triangle")
            } else if connection == nil {
                Text("Reconnect this repository for live status.")
            } else {
                ProgressView()
            }
        }
        .toolbar {
            Button("Refresh", systemImage: "arrow.clockwise") { revision = UUID() }
        }
        .task(id: phase == .active ? [connection?.id, revision] : []) {
            guard phase == .active else { return }
            run = nil
            failure = nil
            guard let repository = connection else { return }
            do {
                while !Task.isCancelled {
                    let result = try await repository.workflowRun(runID)
                    try Task.checkCancellation()
                    guard connection?.id == repository.id else { return }
                    run = result
                    if result.status == "completed" { break }
                    try await Task.sleep(for: .seconds(30))
                }
            } catch {
                guard !Task.isCancelled else { return }
                run = nil
                failure = Workspace.failureMessage(error)
            }
        }
    }
}
