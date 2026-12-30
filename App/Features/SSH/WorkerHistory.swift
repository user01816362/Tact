import SwiftUI

struct WorkerHistory: View {
    @Environment(Workspace.self) private var workspace
    let job: WorkerStatus
    let scope: WorkerScope
    let login: SSHLogin
    @State private var records = [WorkerEvent]()
    @State private var loading = false
    @State private var failed = false

    private func label(_ event: WorkerEvent) -> String {
        switch event.phase {
        case .running: String(localized: "Running")
        case .completed: String(localized: "Completed")
        case .failed: String(localized: "Failed")
        case .interrupted: String(localized: "Interrupted")
        }
    }

    var body: some View {
        DisclosureGroup {
            Text(verbatim: job.id.uuidString).font(.caption.monospaced()).textSelection(.enabled)
            ForEach(records) { item in
                VStack(alignment: .leading) {
                    Text(verbatim: label(item))
                    Text(item.date, style: .relative).font(.caption)
                    if let result = item.result { Text(verbatim: result).textSelection(.enabled) }
                }
            }
            if failed { Text("Could not load results.") }
            if loading { ProgressView() }
            else if job.last != nil {
                Button("Load results") { Task { await load() } }
            }
        } label: {
            VStack(alignment: .leading) {
                Text(verbatim: job.title).lineLimit(2)
                let total = job.continuous ? "∞" : job.runs.formatted()
                Text(verbatim: String(job.id.uuidString.prefix(8)) + " · " + String(job.last?.run ?? 0) + "/" + total)
                if let last = job.last { Text(verbatim: label(last)) }
                else { Text("Queued") }
                if job.stopped { Text("Future runs stopped") }
            }
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        failed = false
        defer { loading = false }
        if records.last?.phase == .running { records.removeLast() }
        do {
            let end = job.last?.run ?? 0
            guard end >= 0 else { throw SSHFailure.invalid }
            records.removeAll { $0.run <= end - 24 }
            var cursor = records.last?.run ?? max(0, end - 24)
            while cursor < end {
                guard workspace.ssh[scope.owner]?.id == login.id else { throw SSHFailure.disconnected }
                let command = try WorkerCommand.events(scope, job.id, cursor).shell()
                let reply = try await SSHCommand.run(command, login: login)
                guard workspace.ssh[scope.owner]?.id == login.id, reply.status == 0,
                      let item = try JSONDecoder().decode([WorkerEvent].self, from: Data(reply.output.utf8)).first,
                      item.run == cursor + 1 else { throw SSHFailure.invalid }
                cursor = item.run
                records.append(item)
                if item.phase == .running { break }
            }
        } catch { failed = true }
    }
}
