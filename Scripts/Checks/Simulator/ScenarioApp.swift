import SwiftUI

@main
struct ScenarioApp: App {
    var body: some Scene {
        WindowGroup {
            ProgressView().task {
                do {
                    precondition(String(localized: "Bots") == "البوتات")
                    precondition(String(localized: "\(2) replies") == "ردّان")
                    try await BotScenario.verify()
                    let step = ToolStep(operation: "read_file", filename: "Schedule.md",
                                        permission: .allowed, state: .completed)
                    let turn = Turn(prompt: "Plan", model: "fixture", steps: [step])
                    _ = interruptedTurn(planner: Agent(access: .ask), plan: turn)
                    let ready = URL.documentsDirectory.appending(path: ".scenarios-passed")
                    try "passed".write(to: ready, atomically: true, encoding: .utf8)
                } catch {
                    fatalError("Offline scenarios failed")
                }
            }
        }
    }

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
