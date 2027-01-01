import Foundation

struct WorkerStore: Sendable {
    let root: URL

    static func write<T: Encodable>(_ value: T, to url: URL, exclusive: Bool = false) throws {
        let data = try JSONEncoder().encode(value)
        if exclusive {
            // Publish a complete record once. Concurrent ticks cannot claim the same run.
            let temp = url.deletingLastPathComponent().appending(path: "." + UUID().uuidString)
            try data.write(to: temp, options: .withoutOverwriting)
            defer { try? FileManager.default.removeItem(at: temp) }
            try FileManager.default.linkItem(at: temp, to: url)
        } else { try data.write(to: url, options: .atomic) }
    }

    static func read<T: Decodable>(_ type: T.Type, _ url: URL) throws -> T {
        try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }

    func folders(_ base: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)
            .filter { UUID(uuidString: $0.lastPathComponent) != nil }
    }

    func folder(_ scope: WorkerScope, _ id: UUID) -> URL {
        root.appending(path: scope.path).appending(path: id.uuidString)
    }

    func jobs(_ scope: WorkerScope) throws -> [WorkerJob] {
        let base = root.appending(path: scope.path)
        guard FileManager.default.fileExists(atPath: base.path) else { return [] }
        return try folders(base).compactMap { dir in
            let file = dir.appending(path: "job.json")
            guard FileManager.default.fileExists(atPath: file.path) else { return nil }
            let job = try Self.read(WorkerJob.self, file)
            guard job.valid, job.scope == scope, job.id.uuidString == dir.lastPathComponent else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return job
        }
    }

    func eventFile(_ job: WorkerJob, _ run: Int) -> URL {
        folder(job.scope, job.id).appending(path: "run-\(run).json")
    }

    func paused(_ job: WorkerJob) -> Bool {
        FileManager.default.fileExists(atPath: folder(job.scope, job.id).appending(path: "pause").path)
    }

    func stopped(_ job: WorkerJob) -> Bool {
        FileManager.default.fileExists(atPath: folder(job.scope, job.id).appending(path: "stop").path)
    }

    func events(_ job: WorkerJob) throws -> [WorkerEvent] {
        let dir = folder(job.scope, job.id)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        let runs = names.compactMap { name -> Int? in
            guard name.hasPrefix("run-"), name.hasSuffix(".json"),
                  let run = Int(name.dropFirst(4).dropLast(5)), run > 0, run < Int.max else { return nil }
            return run
        }.sorted().suffix(24)
        return try runs.map { run in
            let value = try Self.read(WorkerEvent.self, eventFile(job, run))
            guard value.run == run else { throw CocoaError(.fileReadCorruptFile) }
            return value
        }
    }

    func handle(_ command: WorkerCommand, config: WorkerConfig) throws -> Data {
        let scope: WorkerScope
        switch command {
        case .list(let target): scope = target
        case .submit(let job):
            scope = job.scope
            guard job.page.map({ config.allowedPages.contains($0) }) ?? true,
                  job.valid, job.model == config.model, job.destination == config.endpoint.absoluteString,
                  try jobs(scope).count < 100 else { throw CocoaError(.fileWriteNoPermission) }
            let dir = folder(scope, job.id)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try Self.write(job, to: dir.appending(path: "job.json"), exclusive: true)
        case .pause(let target, let id, let flag):
            scope = target
            guard let job = try jobs(scope).first(where: { $0.id == id }), !stopped(job) else {
                throw CocoaError(.fileNoSuchFile)
            }
            let url = folder(scope, id).appending(path: "pause")
            if flag { try Self.write(true, to: url) }
            else if paused(job) { try FileManager.default.removeItem(at: url) }
        case .stop(let target, let id):
            scope = target
            guard try jobs(scope).contains(where: { $0.id == id }) else { throw CocoaError(.fileNoSuchFile) }
            try Self.write(true, to: folder(scope, id).appending(path: "stop"))
        case .events(let target, let id, let cursor):
            guard let job = try jobs(target).first(where: { $0.id == id }), cursor >= 0
            else { throw CocoaError(.fileNoSuchFile) }
            let next = try events(job).first { $0.run > cursor }
            return try JSONEncoder().encode(next.map { [$0] } ?? [])
        }
        let status = try jobs(scope).map { job in
            let last = try events(job).last.map {
                WorkerEvent(id: $0.id, run: $0.run, date: $0.date, phase: $0.phase, result: nil)
            }
            return WorkerStatus(id: job.id, runs: job.runs, continuous: job.continuous == true,
                                title: String(decoding: job.prompt.utf8.prefix(72), as: UTF8.self),
                                stopped: stopped(job), last: last, paused: paused(job), intervalMinutes: job.intervalMinutes ?? 60)
        }
        let checked = try? Self.read(Date.self, root.appending(path: "heartbeat"))
        return try JSONEncoder().encode(WorkerReport(version: 1, scope: scope, destination: config.endpoint.absoluteString,
                                                     model: config.model, pages: config.allowedPages, checked: checked, jobs: status, deploymentControls: true))
    }
}
