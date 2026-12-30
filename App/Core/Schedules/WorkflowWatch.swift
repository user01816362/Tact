import Foundation

struct WorkflowWatch: Codable, Identifiable {
    struct Event: Codable, Identifiable {
        var id = UUID()
        var date = Date()
        let status: String
    }

    var id = UUID()
    let owner: UUID
    let repository: String
    let run: Int
    var events: [Event] = []
    var completed = false
    var followUp: ScheduledPrompt?
}

extension Workspace {
    func trackWorkflow(_ run: Int, repository: String, owner: UUID) {
        guard run > 0, data.identity(for: owner) != nil else { return }
        let old = data.watches
        var items = old ?? []
        guard !items.contains(where: { $0.owner == owner && $0.repository == repository && $0.run == run }) else { return }
        items.insert(WorkflowWatch(owner: owner, repository: repository, run: run), at: 0)
        data.watches = items
        if !save() { data.watches = old }
    }

    func editWatch(_ id: UUID, remove: Bool = false, followUp: ScheduledPrompt? = nil) {
        let old = data.watches
        guard let index = old?.firstIndex(where: { $0.id == id }) else { return }
        if remove { data.watches?.remove(at: index) }
        else if old?[index].completed == false { data.watches?[index].followUp = followUp }
        if !save() { data.watches = old }
    }

    func checkWorkflows() async {
        for watch in data.watches ?? [] where !watch.completed {
            guard !Task.isCancelled else { return }
            guard let connection = repositories[watch.owner], connection.name == watch.repository,
                  let run = try? await connection.workflowRun(watch.run), !Task.isCancelled,
                  repositories[watch.owner]?.id == connection.id,
                  let index = data.watches?.firstIndex(where: { $0.id == watch.id && !$0.completed }),
                  var latest = data.watches?[index] else { continue }
            let status = run.conclusion ?? run.status
            guard latest.events.last?.status != status || run.status == "completed" else { continue }
            let old = data.watches
            let schedules = data.schedules
            latest.events = Array(latest.events.suffix(39)) + [.init(status: String(status.prefix(80)))]
            latest.completed = run.status == "completed"
            if latest.completed, let follow = latest.followUp {
                // Commit the terminal event and queued follow-up together. Never feed logs to a model.
                let result = ["success", "failure", "cancelled", "timed_out"].contains(status) ? status : "finished"
                let prompt = ScheduledPrompt(owner: follow.owner, bot: follow.bot, instructions: follow.instructions,
                    endpoint: follow.endpoint, model: follow.model,
                    prompt: follow.prompt + "\nWorkflow #\(watch.run): " + result, date: Date())
                data.schedules = (schedules ?? []) + [prompt]
                latest.followUp = nil
            }
            data.watches?[index] = latest
            if !save() { data.watches = old; data.schedules = schedules }
        }
    }
}
