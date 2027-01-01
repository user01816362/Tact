import Foundation

enum ExecutionChecks {
    static func verify() throws {
        precondition(ParallelCapacity(preference: nil, running: 0).limit == 2)
        precondition(ParallelCapacity(preference: Int.max, running: 0).limit == 2)
        precondition(!ParallelCapacity(preference: 0, running: 0).available)
        precondition(!ParallelCapacity(preference: 1, running: 3).available)
        for limit in ParallelCapacity.range where limit > 0 {
            precondition(ParallelCapacity(preference: limit, running: limit - 1).available)
            precondition(!ParallelCapacity(preference: limit, running: limit).available)
        }
        var history: [PerformanceSample] = []
        for day in (0..<9).reversed() {
            let interval = DateInterval(start: Date(timeIntervalSince1970: Double(day * 86400)), duration: 86400)
            history = PerformanceSample(interval: interval, build: String(day), multipleVersions: false)
                .replacing(in: history)
        }
        precondition(history.compactMap(\.build) == ["8", "7", "6", "5", "4", "3", "2"])
        var corrected = PerformanceSample(interval: history[0].interval, build: nil, multipleVersions: false)
        corrected.hitchSeconds = 0.25
        corrected.animationSeconds = 0
        precondition(corrected.hitchMillisecondsPerSecond == nil)
        corrected.animationSeconds = 10
        precondition(corrected.hitchMillisecondsPerSecond == 25)
        history = corrected.replacing(in: history)
        precondition(history.count == 7 && history.first == corrected && corrected.cpuSeconds == nil)
        let decoded = try JSONDecoder().decode([PerformanceSample].self, from: JSONEncoder().encode(history))
        precondition(decoded == history)

        let photo = UUID()
        let turn = Turn(prompt: "", model: "fixture", imageIDs: [photo])
        let stored = try JSONDecoder().decode(Turn.self, from: JSONEncoder().encode(turn))
        precondition(stored.imageIDs == [photo] && stored.prompt.isEmpty)

        let now = Date()
        let early = now.addingTimeInterval(100)
        let late = now.addingTimeInterval(2000)
        precondition(HostWatch.nextRefresh(prompt: nil, backgroundEnabled: false, now: now) == nil)
        precondition(HostWatch.nextRefresh(prompt: late, backgroundEnabled: false, now: now) == late)
        precondition(HostWatch.nextRefresh(prompt: early, backgroundEnabled: true, now: now) == early)
        precondition(HostWatch.nextRefresh(prompt: late, backgroundEnabled: true, now: now) == now.addingTimeInterval(900))
        let login = UUID()
        let foreground = HostWatch(login: login, mode: .foreground)
        let background = HostWatch(login: login, mode: .background)
        precondition(!foreground.permits(login: login, background: true))
        precondition(foreground.permits(login: login, background: false))
        precondition(background.permits(login: login, background: true))
        precondition(!background.permits(login: UUID(), background: true))
        precondition(!HostWatch(login: login, mode: .manual).permits(login: login, background: false))

        let scope = WorkerScope(profile: UUID(), owner: UUID())
        let job = UUID(), event = UUID()
        func snapshot(_ phase: WorkerEvent.Phase, run: Int = 1, session: UUID) -> HostSnapshot {
            let status = WorkerEvent(id: event, run: run, date: now, phase: phase, result: nil)
            let item = WorkerStatus(id: job, runs: 2, continuous: false, title: "", stopped: false, last: status)
            let report = WorkerReport(version: 1, scope: scope, destination: "", model: "", pages: [], checked: now, jobs: [item])
            return HostSnapshot(report, login: session)
        }
        let running = snapshot(.running, session: login)
        let finished = snapshot(.completed, session: login)
        precondition(finished.change(from: nil) == nil)
        precondition(finished.change(from: running) == .completed)
        precondition(finished.change(from: finished) == nil)
        precondition(snapshot(.failed, session: login).change(from: running) == .failed)
        precondition(snapshot(.interrupted, session: UUID()).change(from: running) == nil)
        precondition(finished.change(from: snapshot(.completed, run: 2, session: login)) == nil)
    }
}
