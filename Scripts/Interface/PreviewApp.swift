import SwiftUI

// Only the manual simulator job substitutes this entry point for TactApp.swift.
@main
struct PreviewApp: App {
    @State private var profiles = Profiles()
    private let screen = ProcessInfo.processInfo.environment["TACT_SCREEN"] ?? "chat"

    @State private var editing = false
    @State private var members: BotRoom?
    @State private var recipients: BotRoom?

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .dynamicTypeSize(screen == "large" ? .accessibility2 : .large)
                .sheet(isPresented: $editing) {
                    SwiftEditor(directory: profiles.active.documents, name: "Schedule.swift",
                                original: "struct Schedule {\n    var days: [String]\n}\n")
                        .environment(profiles.active)
                }
                .sheet(item: $members) { room in
                    GroupPicker(setup: GroupSetup(room: room)) { _ in }
                        .environment(profiles.active)
                }
                .sheet(item: $recipients) { room in
                    ReplySelection(room: room, selection: GroupDraft(targets: room.members, rounds: 2)) { _, _ in }
                        .environment(profiles.active)
                }
                .task {
                    if screen.hasPrefix("arabic") {
                        precondition(String(localized: "Bots") == "البوتات")
                        precondition(String(localized: "\(2) replies") == "ردّان")
                    }
                    if screen == "botchat" {
                        do { try await BotScenario.verify() }
                        catch { fatalError("Offline bot scenario failed: " + error.localizedDescription) }
                    }
                    prepare(profiles.active, screen: screen)
                    // Signal only after SwiftUI has mounted the selected tab and finished presenting its sheet.
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled else { return }
                    let ready = URL.documentsDirectory.appending(path: ".capture-ready")
                    try? screen.write(to: ready, atomically: true, encoding: .utf8)
                }
        }
    }

    private func prepare(_ workspace: Workspace, screen: String) {
        let planner = Agent(access: .ask, symbol: "calendar", accent: "indigo", name: "Planner",
                            instructions: "Plan the week around my appointments and deadlines.")
        let editor = Agent(access: .off, symbol: "pencil", accent: "orange", name: "Editor",
                           instructions: "Edit for clarity and keep the original tone.")
        let reader = Agent(access: .off, accent: "teal", name: "Research Desk",
                           instructions: "Find primary sources and flag gaps in the evidence.")
        workspace.data.agents = [planner, editor, reader]
        workspace.data.provider.select(ModelInfo(id: "Sample model", contextLimit: 8192, efforts: ["low", "high"]))
        workspace.data.provider.effort = "low"
        let plan = Turn(prompt: "What should I finish before Friday?", model: "Sample model",
                        date: .now.addingTimeInterval(-420),
                        steps: [ToolStep(operation: "read_file", filename: "Schedule.md",
                                         permission: .allowed, state: .completed)],
                        reply: "## Thursday\n- [x] Finish the draft by **noon**.\n- [ ] Send the budget to Noor.\n\n| Review | Time |\n| --- | ---: |\n| Draft | 12:00 |\n| Budget | 15:30 |\n\n> Keep Friday morning free for the review.",
                        status: "Completed")
        let direct = Conversation(agent: planner, turns: [plan])
        let request = Turn(prompt: "Shorten the opening paragraph", model: "Sample model",
                           date: .now.addingTimeInterval(-3600),
                           reply: "The new library opens on Saturday at 10 a.m.", status: "Completed")
        var writer = ChatBot()
        writer.copyInstructions(from: editor)
        writer.pinned = true
        var researcher = ChatBot()
        researcher.copyInstructions(from: reader)
        workspace.data.bots = [writer, researcher]
        let bot = Conversation(bot: true, botID: writer.id, agent: writer.identity, turns: [request])
        precondition(workspace.data.participants.count == 5 && writer.id != editor.id)
        let task = UUID()
        let question = RoomMessage(task: task, author: nil, speaker: "You", parent: nil, retryOf: nil,
                                   date: .now.addingTimeInterval(-1820), body: "What can we announce about the library?",
                                   recipients: [researcher.id, writer.id], recipientNames: [reader.name, editor.name])
        let note = RoomMessage(task: task, author: researcher.id, speaker: reader.name,
                               parent: question.id, retryOf: nil, date: .now.addingTimeInterval(-1810),
                               body: "The city confirmed **Saturday at 10 a.m.** The café will open later.")
        let announcement = RoomMessage(task: task, author: writer.id, speaker: editor.name,
                                        parent: note.id, retryOf: nil, date: .now.addingTimeInterval(-1800),
                                        body: "Join us this Saturday at 10 a.m. for the opening of our new library.")
        let room = BotRoom(name: "Library opening", members: [researcher.id, writer.id],
                           messages: [question, note, announcement])
        workspace.data.rooms = [room]
        workspace.data.chats = [direct, bot]
        workspace.openChat(direct.id)
        switch screen {
        case "backoff":
            let request = Turn(prompt: "Check which deadlines are still open.", model: "Sample model")
            workspace.data.chats[0].turns = [request]
            workspace.running = direct.id
            workspace.retry = RetryNotice(attempt: 2, reason: "Waiting for a connection", until: .now.addingTimeInterval(25))
        case "recovery":
            workspace.data.chats[0].turns = [interruptedTurn(planner: planner, plan: plan)]
        case "agents": workspace.tab = .agents
        case "chooser": workspace.presentation = .chooseAgent
        case "agentprofile": workspace.presentation = .identity(.agent(planner.id))
        case "botprofile": workspace.presentation = .identity(.bot(writer.id))
        case "approval":
            let step = ToolStep(operation: "write_file", filename: "Note.txt")
            let review = ToolReview(owner: .bot(writer.id), step: step, agentName: writer.identity.name,
                                    arguments: #"{"name":"Note.txt","text":"Opening hours confirmed."}"#)
            workspace.review = review
            workspace.presentation = .toolReview(review)
        case "bots", "arabicbots", "large": workspace.tab = .bots
        case "match":
            var earlier = Conversation(bot: true, botID: writer.id, agent: writer.identity)
            earlier.turns = (1...19).map { number in
                Turn(prompt: "Revision \(number)", model: "Sample model",
                     reply: "The library opens on Saturday at 10 a.m.", status: "Completed")
            }
            earlier.turns[6].reply = "The children’s room opens at noon."
            workspace.data.chats.append(earlier)
            let inbox = BotInbox(bots: [writer], rooms: [], chats: workspace.data.chats, query: "noon")
            guard let hit = inbox.hits.first, hit.id == earlier.turns[6].id else { fatalError("Wrong result") }
            workspace.tab = .bots
            workspace.botPath = [hit.destination]
        case "botchat":
            workspace.tab = .bots
            workspace.botPath = [.chat(writer.id, session: bot.id)]
            workspace.drafts[bot.id] = "Now write a shorter version for the notice on the front door."
        case "group", "members", "recipients", "arabicgroup":
            workspace.tab = .bots
            workspace.botPath = [.group(room.id)]
            workspace.groupDrafts[room.id] = GroupDraft(text: "@Editor Make it shorter.")
            if screen == "arabicgroup" {
                workspace.groupDrafts[room.id] = GroupDraft(text: "اكتب إعلانًا أقصر ليوم السبت")
            }
            if screen == "members" { members = room }
            if screen == "recipients" { recipients = room }
        case "activity": workspace.tab = .activity
        case "library":
            let url = workspace.documents.appending(path: "Meeting notes.txt")
            try? "Review the draft.".write(to: url, atomically: true, encoding: .utf8)
            workspace.tab = .library
        case "editor":
            workspace.tab = .library
            editing = true
        case "settings", "arabicsettings": workspace.presentation = .profileSettings
        case "providers": workspace.presentation = .providerSettings
        case "model": workspace.presentation = .modelPicker(planner.id)
        case "plugins": workspace.presentation = .plugins(planner.id)
        case "new": workspace.start(planner)
        default: break
        }
    }

    // The simulator exercises archive reopening without a provider account or a real tool invocation.
    private func interruptedTurn(planner: Agent, plan: Turn) -> Turn {
        let profile = UUID()
        let first = Workspace(profile: profile)
        first.data.agents = [planner]
        first.data.provider.model = plan.model
        let read = RunRecovery.Exchange.Result(id: "fixture", operation: "read_file",
                                               input: #"{"name":"Schedule.md"}"#, output: "Draft due Thursday")
        let progress = RunRecovery(endpoint: first.data.provider.endpoint,
                                   exchanges: [.init(content: "I checked your schedule.", actions: [read])])
        var pending = plan
        pending.status = "Running"
        pending.recovery = progress
        pending.reply = progress.prefix + "The first deadline is Thursday at noon."
        first.data.chats = [Conversation(agent: planner, turns: [pending])]
        precondition(first.save())
        let reopened = Workspace(profile: profile)
        guard let turn = reopened.chat?.turns.last else { fatalError("Lost pending turn on relaunch") }
        precondition(turn.id == pending.id && turn.status == "Interrupted" && reopened.running == nil)
        precondition(turn.recovery?.prefix == progress.prefix && turn.steps?.first?.state == .completed)
        reopened.data.agents[0].disabledTools = ["read_file"]
        reopened.resume(turn.id)
        precondition(reopened.issue == Provider.Failure.changed.localizedDescription && reopened.running == nil)
        reopened.discardRecovery(turn.id)
        let cleared = Workspace(profile: profile)
        precondition(cleared.chat?.turns.last?.recovery == nil && cleared.chat?.turns.last?.reply == pending.reply)
        cleared.resume(turn.id)
        precondition(cleared.running == nil && cleared.presentation == nil)
        return turn
    }
}
