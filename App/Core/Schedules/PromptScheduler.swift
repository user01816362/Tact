import Foundation

extension Workspace {
    func schedule(_ prompt: String, for owner: Identity, at date: Date) -> Bool {
        let provider = data.provider(for: owner.id)
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let agent = owner.resolve(in: data), !provider.model.isEmpty, date > Date(),
              (1...8192).contains(text.utf8.count), data.bot(owner.id)?.paused != true else { return false }
        let item = ScheduledPrompt(owner: owner.id, bot: owner.isBot, instructions: agent.instructions,
                                   endpoint: provider.endpoint, model: provider.model, prompt: text, date: date)
        let previous = data.schedules
        data.schedules = (previous ?? []) + [item]
        if save() { updateReminder(item); return true }
        data.schedules = previous
        return false
    }

    func cancelSchedule(_ id: UUID) {
        let previous = data.schedules
        data.schedules?.removeAll { $0.id == id }
        guard save() else { data.schedules = previous; return }
        if let old = previous?.first(where: { $0.id == id }) { updateReminder(old) }
    }

    func runDuePrompt() {
        guard running == nil, presentation == nil, speech.playing == nil,
              let item = data.schedules?.filter({ $0.eligible(at: Date()) }).min(by: { $0.date < $1.date }),
              let index = data.schedules?.firstIndex(where: { $0.id == item.id }) else { return }
        let provider = data.provider(for: item.owner)
        guard let owner = data.identity(for: item.owner), owner.isBot == item.bot,
              var agent = owner.resolve(in: data), agent.instructions == item.instructions,
              data.bot(item.owner)?.paused != true, provider.endpoint == item.endpoint,
              provider.model == item.model, (try? provider.key().isEmpty) == false else {
            data.schedules?[index].blocked = true
            save()
            return
        }
        guard !data.chats.contains(where: { $0.agent.id == item.owner && activeRun($0.id) }) else { return }
        agent.access = .off
        let chat = Conversation(id: item.id, bot: item.bot, botID: item.bot ? item.owner : nil, agent: agent)
        // run() saves the queue removal and the new turn together before the first request.
        let previous = data.schedules
        data.schedules?.remove(at: index)
        guard run(item.prompt, in: chat, provider: provider) else { data.schedules = previous; return }
        updateReminder(item)
    }
}
