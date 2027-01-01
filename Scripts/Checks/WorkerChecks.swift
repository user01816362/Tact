import Foundation

@main
enum WorkerChecks {
    static func main() async throws {
        let html = "<main>Read me<form>private</form><script>throw 1</script><p hidden>secret</p></main>"
        let text = try await WorkerBrowser.extract(html)
        precondition(text == "Read me")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let config = WorkerConfig(endpoint: URL(string: "https://example.invalid/chat")!, model: "fixture", token: "fake")
        let store = WorkerStore(root: root)
        let scope = WorkerScope(profile: UUID(), owner: UUID())
        let job = WorkerJob(scope: scope, destination: config.endpoint.absoluteString, model: config.model,
                            instructions: "Be concise", prompt: "Test", runs: 2)
        var rejected = job
        rejected.page = "https://example.invalid/private"
        precondition((try? store.handle(.submit(rejected), config: config)) == nil)
        let submit = WorkerCommand.submit(job)
        let shell = try submit.shell()
        precondition(!shell.contains(job.instructions))
        let result = try store.handle(submit, config: config)
        let report = try JSONDecoder().decode(WorkerReport.self, from: result)
        precondition(report.jobs.first?.id == job.id && report.checked == nil)
        precondition((try? store.handle(submit, config: config)) == nil)
        let other = WorkerScope(profile: scope.profile, owner: UUID())
        precondition((try? store.handle(.stop(other, job.id), config: config)) == nil)
        precondition(report.deploymentControls == true)
        precondition((try? store.handle(.pause(other, job.id, true), config: config)) == nil)
        _ = try store.handle(.pause(scope, job.id, true), config: config)
        precondition(store.paused(job))
        try await store.tick(config)
        let skipped = try store.events(job)
        precondition(skipped.isEmpty)
        _ = try store.handle(.pause(scope, job.id, false), config: config)
        precondition(!store.paused(job))
        var watch = job
        watch.id = UUID()
        let address = "https://example.invalid/watch"
        watch.page = address
        var pageConfig = config
        pageConfig.pages = [address]
        _ = try store.handle(.submit(watch), config: pageConfig)
        try await store.advance(watch, config: pageConfig) { [watch] settings, _ in
            _ = try store.handle(.pause(scope, watch.id, true), config: settings)
            return WorkerConfig.Page(digest: Data([1]), text: "changed")
        }
        let afterPause = try store.events(watch)
        precondition(afterPause.isEmpty && store.paused(watch))
        _ = try store.handle(.pause(scope, watch.id, false), config: pageConfig)
        try Data([1]).write(to: store.folder(scope, watch.id).appending(path: "digest"))
        try await store.advance(watch, config: pageConfig) { _, _ in
            WorkerConfig.Page(digest: Data([1]), text: "unchanged")
        }
        let resumed = try store.events(watch)
        precondition(resumed.count == 1 && resumed.first?.phase == .completed && resumed.first?.run == 1)
        _ = try store.handle(.stop(scope, watch.id), config: pageConfig)
        var invalid = job
        invalid.intervalMinutes = 0
        precondition(!invalid.valid)
        let event = WorkerEvent(id: UUID(), run: 1, date: Date(timeIntervalSince1970: 1), phase: .running, result: nil)
        try WorkerStore.write(event, to: store.eventFile(job, 1), exclusive: true)
        try await store.tick(config)
        try await store.tick(config)
        let bytes = try store.handle(.events(scope, job.id, 0), config: config)
        let events = try JSONDecoder().decode([WorkerEvent].self, from: bytes)
        precondition(events.count == 1 && events.first?.phase == .interrupted && events.first?.id == event.id)
        let tail = try store.handle(.events(scope, job.id, 1), config: config)
        precondition(String(decoding: tail, as: UTF8.self) == "[]")
        _ = try store.handle(.stop(scope, job.id), config: config)
        precondition(store.stopped(job))
    }
}
