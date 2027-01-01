import Foundation

// Keep counts and opaque event identities only. Job prompts, destinations and results stay in the host screen.
struct HostSnapshot {
    let login: UUID
    let fetched: Date
    let checked: Date?
    let running: Int
    let queued: Int
    let failed: Int
    let latest: [UUID: HostRunStamp]
    var unavailable = false
    var needsAttention: Bool { unavailable || running > 0 || queued > 0 || failed > 0 }

    init(_ report: WorkerReport, login: UUID) {
        self.login = login
        fetched = Date()
        checked = report.checked
        latest = report.jobs.reduce(into: [:]) { stamps, job in
            if let last = job.last {
                stamps[job.id] = HostRunStamp(event: last.id, run: last.run, phase: last.phase)
            }
        }
        running = report.jobs.count { $0.last?.phase == .running }
        queued = report.jobs.count {
            !$0.stopped && $0.paused != true && $0.last?.phase != .running && ($0.continuous || ($0.last?.run ?? 0) < $0.runs)
        }
        failed = report.jobs.count { $0.last?.phase == .failed || $0.last?.phase == .interrupted }
    }
}

extension WorkerReport {
    func matches(_ expected: WorkerScope) -> Bool {
        version == 1 && scope == expected &&
            Set(jobs.map(\.id)).count == jobs.count && Set(pages).count == pages.count &&
            jobs.allSatisfy { job in
                guard WorkerJob.intervals.contains(job.intervalMinutes ?? 60), (1...24).contains(job.runs) else { return false }
                guard let event = job.last else { return true }
                return event.run > 0 && (job.continuous || event.run <= job.runs) && event.result == nil
            }
    }

    func accepts(_ job: WorkerJob) -> Bool {
        scope == job.scope && destination == job.destination && model == job.model &&
            (job.page.map { pages.contains($0) } ?? true) && checked != nil
    }
}
