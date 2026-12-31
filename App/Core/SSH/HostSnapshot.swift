import Foundation

// Keep counts only. Job prompts, destinations and results stay in the host screen.
struct HostSnapshot {
    let login: UUID
    let fetched: Date
    let checked: Date?
    let running: Int
    let queued: Int
    let failed: Int
    var unavailable = false

    init(_ report: WorkerReport, login: UUID) {
        self.login = login
        fetched = Date()
        checked = report.checked
        running = report.jobs.count { $0.last?.phase == .running }
        queued = report.jobs.count {
            !$0.stopped && $0.last?.phase != .running && ($0.continuous || ($0.last?.run ?? 0) < $0.runs)
        }
        failed = report.jobs.count { $0.last?.phase == .failed || $0.last?.phase == .interrupted }
    }
}
