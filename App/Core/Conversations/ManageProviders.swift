import Foundation

extension Workspace {
    var canChangeConnections: Bool { running == nil && parallelReplies.isEmpty }

    func saveConnection(_ value: Provider, token: String, replacing oldEndpoint: String?) throws {
        guard canChangeConnections, value.url != nil, !value.model.isEmpty,
              !token.isEmpty, proxyAccess.client?.isManagementKey(token) != true, value.namespace == data.provider.namespace else { throw Provider.Failure.configuration }
        var connections = data.connections
        guard !connections.contains(where: { $0.endpoint == value.endpoint && $0.endpoint != oldEndpoint }) else {
            throw ConnectionError.duplicate
        }
        if let oldEndpoint {
            guard let index = connections.firstIndex(where: { $0.endpoint == oldEndpoint }) else { throw Provider.Failure.changed }
            connections[index] = value
        } else {
            connections.append(value)
        }
        let previous = data
        let previousKey = try value.key()
        try value.save(token)
        data.replaceProviders(connections)
        data.recordConnection(value.endpoint, replacing: oldEndpoint)
        guard save() else {
            data = previous
            try value.save(previousKey)
            throw Provider.Failure.storage
        }
        if let oldEndpoint, oldEndpoint != value.endpoint,
           let old = previous.connections.first(where: { $0.endpoint == oldEndpoint }) {
            try old.save("")
        }
    }

    func setDefault(_ provider: Provider) {
        guard canChangeConnections, data.connections.contains(provider) else { return }
        let previous = data
        data.replaceProviders([provider] + data.connections.filter { $0.endpoint != provider.endpoint })
        if !save() { data = previous }
    }

    func removeConnection(_ provider: Provider) throws {
        guard canChangeConnections, data.connections.contains(provider) else { throw Provider.Failure.changed }
        let previous = data
        let key = try provider.key()
        try provider.save("")
        data.providerAdded?[provider.endpoint] = nil
        data.providerUsed?[provider.endpoint] = nil
        data.replaceProviders(data.connections.filter { $0.endpoint != provider.endpoint })
        if !save() {
            data = previous
            try provider.save(key)
            throw Provider.Failure.storage
        }
    }

    func canSelectModel(for id: UUID) -> Bool {
        guard data.participants.contains(where: { $0.id == id }), !activeSpeakers.contains(id) else { return false }
        if running == nil && parallelReplies.isEmpty { return true }
        return !data.chats.contains { $0.agent.id == id && activeRun($0.id) }
    }

    @discardableResult
    func selectModel(_ selection: Provider?, for id: UUID) -> Bool {
        guard canSelectModel(for: id) else { return false }
        if let selection, !data.connections.contains(where: { $0.endpoint == selection.endpoint }) { return false }
        let previous = data
        var choices = data.modelChoices ?? [:]
        choices[id] = selection.map(ModelChoice.init)
        data.modelChoices = choices
        data.recordUse(selection?.endpoint ?? data.provider.endpoint)
        data.rememberModel(selection ?? data.provider)
        if let index = data.bots?.firstIndex(where: { $0.id == id }) {
            data.bots?[index].model = nil
            data.bots?[index].modelEndpoint = nil
        }
        guard save() else { data = previous; return false }
        return true
    }
}

enum ConnectionError: LocalizedError {
    case duplicate

    var errorDescription: String? {
        String(localized: "This endpoint is already saved. Edit its existing connection.")
    }
}
