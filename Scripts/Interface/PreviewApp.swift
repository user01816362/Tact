import SwiftUI

// Only the manual simulator job substitutes this entry point for TactApp.swift.
@main
struct PreviewApp: App {
    @State private var profiles = Profiles()

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .task {
                    let screen = ProcessInfo.processInfo.environment["TACT_SCREEN"] ?? "chat"
                    prepare(profiles.active, screen: screen)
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
                        reply: "## Thursday\n- Finish the draft by **noon**.\n- Send the budget to Noor.\n\nKeep Friday morning free for the review.",
                        status: "Completed")
        let direct = Conversation(agent: planner, turns: [plan])
        let request = Turn(prompt: "Shorten the opening paragraph", model: "Sample model",
                           date: .now.addingTimeInterval(-3600),
                           reply: "The new library opens on Saturday at 10 a.m.", status: "Completed")
        let bot = Conversation(bot: true, agent: editor, turns: [request])
        let note = RoomMessage(task: UUID(), author: reader.id, speaker: reader.name,
                               parent: nil, retryOf: nil, date: .now.addingTimeInterval(-1800),
                               body: "The city confirmed the opening date yesterday.")
        workspace.data.rooms = [BotRoom(name: "Library opening", members: [reader.id, editor.id], messages: [note])]
        workspace.data.chats = [direct, bot]
        workspace.openChat(direct.id)
        switch screen {
        case "agents": workspace.tab = .agents
        case "bots": workspace.tab = .bots
        case "activity": workspace.tab = .activity
        case "library":
            let url = workspace.documents.appending(path: "Meeting notes.txt")
            try? "Review the draft.".write(to: url, atomically: true, encoding: .utf8)
            workspace.tab = .library
        case "settings": workspace.presentation = .profileSettings
        case "new": workspace.start(planner)
        default: break
        }
    }
}
