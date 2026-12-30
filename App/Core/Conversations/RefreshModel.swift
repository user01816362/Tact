import Foundation

extension Workspace {
    // Refresh the same selection without turning an inherited default into an override.
    func refreshModel(for id: UUID) async throws {
        let source = data.provider(for: id)
        guard !source.model.isEmpty, running == nil, !activeSpeakers.contains(id) else { return }
        let token = try source.key()
        let models = try await source.models(token: token)
        try Task.checkCancellation()
        guard let model = models.first(where: { $0.id == source.model }) else { throw Provider.Failure.incomplete }
        guard running == nil, !activeSpeakers.contains(id), data.identity(for: id) != nil,
              !data.chats.contains(where: { $0.agent.id == id && activeRun($0.id) }),
              source == data.provider(for: id), try source.key() == token else { return }
        var refreshed = source
        refreshed.select(model)
        guard source != refreshed else { return }
        let previous = data
        if data.modelChoices?[id] != nil || data.bot(id)?.model != nil {
            var choices = data.modelChoices ?? [:]
            choices[id] = ModelChoice(refreshed)
            data.modelChoices = choices
        } else if data.provider == source {
            data.provider = refreshed
        } else { return }
        if !save() {
            data = previous
            throw Provider.Failure.storage
        }
    }
}
