import Foundation

enum InterfaceChecks {
    static func verify() throws {
        let turn = Turn(prompt: "Test", model: "fixture")
        let original = Conversation(agent: Agent(), turns: [turn])
        let legacy = try JSONEncoder().encode(original)
        var chat = try JSONDecoder().decode(Conversation.self, from: legacy)
        precondition(chat.pinned == nil && chat.favorite == nil && ChatFilter.unfiled.includes(chat))
        chat.pinned = true
        chat.favorite = true
        chat.folder = "مشاريع"
        let copy = try JSONDecoder().decode(Conversation.self, from: JSONEncoder().encode(chat))
        precondition(ChatFilter.folder("مشاريع").includes(copy) && ChatFilter.favorites.includes(copy))
        precondition(copy.pinned == true && !ChatFilter.unfiled.includes(copy))
        let branch = copy.branch(before: turn.id)
        precondition(branch?.folder == chat.folder && branch?.pinned == nil && branch?.favorite == nil)

        let scope = WorkerScope(profile: UUID(), owner: UUID())
        func status(_ phase: WorkerEvent.Phase?, stopped: Bool = false) -> WorkerStatus {
            let event = phase.map { WorkerEvent(id: UUID(), run: 1, date: Date(), phase: $0, result: nil) }
            return WorkerStatus(id: UUID(), runs: 1, continuous: false, title: "", stopped: stopped, last: event)
        }
        let jobs = [status(nil), status(.running), status(.failed), status(.interrupted),
                    status(.completed), status(nil, stopped: true)]
        let report = WorkerReport(version: 1, scope: scope, destination: "", model: "", pages: [], checked: nil, jobs: jobs)
        let snapshot = HostSnapshot(report, login: UUID())
        precondition(snapshot.running == 1 && snapshot.queued == 1 && snapshot.failed == 2)
    }
}
