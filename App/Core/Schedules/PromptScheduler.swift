import Foundation

extension Workspace {
    func schedule(_ prompt: String, for owner: Identity, at date: Date, frequency: ScheduledPrompt.Frequency = .once,
                  background: Bool = false, reads: Bool = false, replacing id: UUID? = nil) -> Bool {
        let provider = data.provider(for: owner.id)
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let agent = owner.resolve(in: data), !provider.model.isEmpty, date > Date(),
              (1...8192).contains(text.utf8.count), data.bot(owner.id)?.paused != true else { return false }
        let selected = skill(for: owner.id, prompt: text)
        guard SkillDocument.command(text) == nil || selected != nil else {
            issue = String(localized: "Choose an enabled skill for this identity.")
            return false
        }
        guard !reads || (selected == nil && agent.supportsScheduledReads && provider.selectedModel?.allowsTools == true) else { return false }
        let item = ScheduledPrompt(owner: owner.id, bot: owner.isBot, instructions: agent.instructions,
                                   endpoint: provider.endpoint, model: provider.model, prompt: text, date: date, frequency: frequency, skillVersion: selected?.id, workspaceReads: reads, background: background)
        let previous = data.schedules
        let old = previous?.first { $0.id == id && $0.owner == owner.id }
        guard id == nil || old != nil else { return false }
        data.schedules = (previous ?? []).filter { $0.id != id } + [item]
        if save() {
            if let old { updateReminder(old) }
            updateReminder(item)
            BackgroundPrompts.refresh()
            return true
        }
        data.schedules = previous
        return false
    }

    func pauseSchedule(_ id: UUID, paused: Bool) {
        guard let index = data.schedules?.firstIndex(where: { $0.id == id }),
              let old = data.schedules?[index] else { return }
        var updated = old
        updated.paused = paused
        if !paused, updated.date < .now {
            updated.date = updated.next(after: .now)?.date ?? Date.now.addingTimeInterval(60)
        }
        data.schedules?[index] = updated
        guard save() else { data.schedules?[index] = old; return }
        updateReminder(updated)
        BackgroundPrompts.refresh()
    }

    func cancelSchedule(_ id: UUID) {
        let previous = data.schedules
        data.schedules?.removeAll { $0.id == id }
        guard save() else { data.schedules = previous; return }
        BackgroundPrompts.refresh()
        if let old = previous?.first(where: { $0.id == id }) { updateReminder(old) }
    }

    func runDuePrompt(background: Bool = false, allowParallel: Bool = false) {
        // Advance missed repeats without replaying them or sending a burst on launch.
        let now = Date()
        if let index = data.schedules?.firstIndex(where: {
            (!background || $0.background == true) && $0.enabled && $0.repeating && $0.expired(at: now)
        }), let expired = data.schedules?[index], let next = expired.occurrence(at: now) {
            data.schedules?[index] = next
            guard save() else { data.schedules?[index] = expired; return }
            updateReminder(expired)
            updateReminder(next)
        }
        let busy = Set(data.chats.filter { activeRun($0.id) }.map { $0.agent.id }).union(activeSpeakers)
        guard running == nil || (allowParallel && parallelCapacity.available),
              presentation == nil, speech.playing == nil,
              let item = data.schedules?.filter({
                  (!background || $0.background == true) && $0.eligible(at: now) && !busy.contains($0.owner)
              }).min(by: { $0.date < $1.date }),
              let index = data.schedules?.firstIndex(where: { $0.id == item.id }) else { return }
        let provider = data.provider(for: item.owner)
        guard let owner = data.identity(for: item.owner), owner.isBot == item.bot,
              var agent = owner.resolve(in: data), agent.instructions == item.instructions,
              data.bot(item.owner)?.paused != true,
              item.skillVersion == skill(for: item.owner, prompt: item.prompt)?.id,
              SkillDocument.command(item.prompt) == nil || item.skillVersion != nil,
              item.workspaceReads != true || (item.skillVersion == nil && agent.supportsScheduledReads && provider.selectedModel?.allowsTools == true), provider.endpoint == item.endpoint,
              provider.model == item.model, (try? provider.key().isEmpty) == false else {
            data.schedules?[index].blocked = true
            save()
            return
        }
        guard !data.chats.contains(where: { $0.id == item.id }) else { return }
        if item.workspaceReads == true {
            agent.pluginServers = nil
            agent.extraGrants = []
            agent.disabledTools = Set(ToolSpec.available.map(\.id)).subtracting(["list_files", "read_file"])
                .union(agent.disabledTools ?? [])
        } else { agent.access = .off }
        let chat = Conversation(id: item.id, bot: item.bot, botID: item.bot ? item.owner : nil, agent: agent)
        // Both paths save the queue removal and the new turn together before the first request.
        let previous = data.schedules
        data.schedules?.remove(at: index)
        let next = item.next(after: Date())
        if let next { data.schedules?.append(next) }
        if running != nil {
            data.chats.insert(chat, at: 0)
            guard startParallel(item.prompt, at: 0, provider: provider, scheduled: true) else {
                data.chats.removeFirst()
                data.schedules = previous
                return
            }
        } else if !run(item.prompt, in: chat, provider: provider) {
            data.schedules = previous
            return
        }
        BackgroundPrompts.refresh()
        updateReminder(item)
        if let next { updateReminder(next) }
    }
}

extension Profiles {
    struct ScheduleWake: Equatable {
        let profile: UUID
        let date: Date
    }

    var scheduleWake: ScheduleWake? {
        let now = Date()
        var earliest: Date?
        for session in workspaces {
            for item in session.data.schedules ?? [] where session.profile == current || item.background == true {
                guard item.pending(at: now) else { continue }
                earliest = min(earliest ?? item.date, item.date)
            }
        }
        return earliest.map { ScheduleWake(profile: current, date: $0) }
    }
}

extension Agent {
    var supportsScheduledReads: Bool {
        access == .automatic && ["list_files", "read_file"].allSatisfy { operation in
            !requiresReview(operation) && permittedTools.contains { $0.id == operation }
        }
    }
}
