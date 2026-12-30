import Foundation

// An identity can choose a model without copying credentials or transport settings.
struct ModelChoice: Codable {
    let endpoint: String
    let model: ModelInfo
    let effort: String?
    let contextLimit: Int?
    let manualEffort: Bool?

    init(_ provider: Provider) {
        endpoint = provider.endpoint
        model = provider.selectedModel ?? ModelInfo(id: provider.model)
        effort = provider.effort
        contextLimit = provider.manualContextLimit
        manualEffort = provider.manualEffort
    }

    func applying(to connection: Provider) -> Provider {
        var result = connection
        result.select(model)
        result.manualContextLimit = contextLimit
        result.manualEffort = manualEffort
        result.effort = effort.flatMap { result.availableEfforts.contains($0) ? $0 : nil }
        return result
    }
}

extension Archive {
    var connections: [Provider] {
        let active = provider.model.isEmpty ? [] : [provider]
        return active + (savedProviders ?? []).filter { $0.endpoint != provider.endpoint }
    }

    func provider(for id: UUID) -> Provider {
        if let choice = modelChoices?[id], let source = connections.first(where: { $0.endpoint == choice.endpoint }) {
            return choice.applying(to: source)
        }
        var selected = provider
        if let bot = bot(id), let model = bot.model, bot.modelEndpoint == provider.endpoint, model != provider.model {
            selected.select(ModelInfo(id: model))
        }
        return selected
    }

    mutating func replaceProviders(_ values: [Provider]) {
        let namespace = provider.namespace
        provider = values.first ?? Provider(namespace: namespace)
        savedProviders = Array(values.dropFirst())
        let endpoints = Set(values.map(\.endpoint))
        if let transcription, transcription.serviceID == nil, !endpoints.contains(transcription.endpoint) { self.transcription = nil }
        modelChoices = modelChoices?.filter { endpoints.contains($0.value.endpoint) }
    }
}
