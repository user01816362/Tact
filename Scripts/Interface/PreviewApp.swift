import SwiftUI

// Only the manual simulator job substitutes this entry point for TactApp.swift.
@main
struct PreviewApp: App {
    @State private var profiles = Profiles()

    @State private var editing = false

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .sheet(isPresented: $editing) {
                    SwiftEditor(directory: profiles.active.documents, name: "Schedule.swift",
                                original: "struct Schedule {\n    var days: [String]\n}\n")
                        .environment(profiles.active)
                }
                .task {
                    let screen = ProcessInfo.processInfo.environment["TACT_SCREEN"] ?? "chat"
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
        let note = RoomMessage(task: UUID(), author: researcher.id, speaker: reader.name,
                               parent: nil, retryOf: nil, date: .now.addingTimeInterval(-1800),
                               body: "The city confirmed the opening date yesterday.")
        let room = BotRoom(name: "Library opening", members: [researcher.id, writer.id], messages: [note])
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
        case "bots": workspace.tab = .bots
        case "botchat":
            workspace.tab = .bots
            workspace.botPath = [.chat(writer.id, session: bot.id)]
            workspace.drafts[bot.id] = "Now write a shorter version for the notice on the front door."
        case "group":
            workspace.tab = .bots
            workspace.botPath = [.group(room.id)]
            workspace.groupDrafts[room.id] = GroupDraft(text: "@Editor Write the announcement.")
        case "activity": workspace.tab = .activity
        case "library":
            let url = workspace.documents.appending(path: "Meeting notes.txt")
            try? "Review the draft.".write(to: url, atomically: true, encoding: .utf8)
            workspace.tab = .library
        case "editor":
            workspace.tab = .library
            editing = true
        case "settings": workspace.presentation = .profileSettings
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
