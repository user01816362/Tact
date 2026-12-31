import Foundation

enum InterfaceChecks {
    static func verify() throws {
        let idle = ActivityCounts(chats: 2, groups: 1, running: 0, approvals: 0, queued: 0, scheduled: 1, inbox: 0, terminals: 0)
        let busy = ActivityCounts(chats: 3, groups: 0, running: 2, approvals: 1, queued: 1, scheduled: 0, inbox: 2, terminals: 1)
        let total = ActivityCounts.combined([idle, busy]).summary(at: .now)
        precondition(total.allProfiles == true && total.chats == 5 && total.groups == 1)
        precondition(total.active && total.waiting && total.approvals == 1 && total.tasks == 2)
        precondition(total.queued == 1 && total.scheduled == 1 && total.inbox == 2 && total.terminals == 1)
        precondition(!idle.summary(at: .now).waiting && idle.summary(at: .now).allProfiles == false)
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

        var unrelated = chat
        unrelated.id = UUID()
        var folderChats = [chat, unrelated]
        ChatFolders.update(&folderChats, within: [chat.id], folder: "مشاريع", to: "Work")
        precondition(folderChats[0].folder == "Work" && folderChats[1].folder == "مشاريع")
        ChatFolders.update(&folderChats, within: [chat.id], folder: "Work", to: nil)
        precondition(folderChats[0].folder == nil && folderChats[0].turns.first?.id == turn.id)
        precondition(!ChatFolders.available(" Other ", replacing: "Work", among: ["Work", "other"]))
        precondition(ChatFolders.clean("  ") == nil && ChatFolders.clean(String(repeating: "a", count: 65)) == nil)
        precondition(!chat.acceptsParallelReply)
        chat.turns[0].status = "Completed"
        precondition(chat.acceptsParallelReply)
        chat.followUps = [.init(text: "pending", photos: [])]
        precondition(!chat.acceptsParallelReply)
        precondition(Conversation(agent: Agent()).acceptsParallelReply)

        let scope = WorkerScope(profile: UUID(), owner: UUID())
        func status(_ phase: WorkerEvent.Phase?, stopped: Bool = false) -> WorkerStatus {
            let event = phase.map { WorkerEvent(id: UUID(), run: 1, date: Date(), phase: $0, result: nil) }
            return WorkerStatus(id: UUID(), runs: 1, continuous: false, title: "", stopped: stopped, last: event)
        }
        let jobs = [status(nil), status(.running), status(.failed), status(.interrupted),
                    status(.completed), status(nil, stopped: true)]
        let report = WorkerReport(version: 1, scope: scope, destination: "", model: "", pages: [], checked: nil, jobs: jobs)
        precondition(report.matches(scope) && !report.matches(WorkerScope(profile: UUID(), owner: scope.owner)))
        let duplicate = WorkerReport(version: 1, scope: scope, destination: "", model: "", pages: [],
                                     checked: nil, jobs: [jobs[0], jobs[0]])
        precondition(!duplicate.matches(scope))
        let idleReport = WorkerReport(version: 1, scope: scope, destination: "server", model: "fixture",
                                      pages: [], checked: .now, jobs: [status(.completed)])
        precondition(!HostSnapshot(idleReport, login: UUID()).needsAttention)
        let job = WorkerJob(scope: scope, destination: "server", model: "fixture", instructions: "", prompt: "test", runs: 1)
        precondition(idleReport.accepts(job) && !report.accepts(job))
        let snapshot = HostSnapshot(report, login: UUID())
        precondition(snapshot.running == 1 && snapshot.queued == 1 && snapshot.failed == 2)
    }
}
