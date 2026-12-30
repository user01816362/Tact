import Foundation

struct ModelInfo: Codable, Equatable, Identifiable, Sendable {
    let id: String
    var name: String?
    var contextLimit: Int?
    var allowsImages: Bool?
    var allowsTools: Bool?
    var efforts: [String] = []
    var allowsEffort: Bool?
    var catalogLevels: Bool?
    var nestedReasoning: Bool?
    var chatCompatible: Bool?

    static func suggestedChat(in models: [ModelInfo]) -> ModelInfo? {
        let confirmed = models.filter { $0.chatCompatible == true }
        return confirmed.first(where: { $0.allowsTools == true }) ?? confirmed.first
    }
}

extension Provider {
    var selectedModel: ModelInfo? { selection?.id == model ? selection : nil }

    var contextLimit: Int? {
        guard !model.isEmpty else { return nil }
        if let limit = selectedModel?.contextLimit, limit > 0 { return limit }
        return nil
    }

    var availableEfforts: [String] {
        guard service != .anthropic, let model = selectedModel, model.allowsEffort != false,
              model.catalogLevels == true else { return [] }
        return model.efforts
    }

    mutating func select(_ info: ModelInfo) {
        model = info.id
        selection = info
        if let effort, !availableEfforts.contains(effort) { self.effort = nil }
    }

    func applyOptions(to body: inout [String: Any]) {
        guard body["model"] as? String == model else { return }
        let vendor = service
        if let effort, availableEfforts.contains(effort) {
            if vendor == .openRouter || selectedModel?.nestedReasoning == true {
                body["reasoning"] = ["effort": effort]
            } else {
                body["reasoning_effort"] = effort
            }
        }
        // OpenRouter sends usage automatically. Unknown servers may reject the optional field.
        guard body["stream"] as? Bool == true, vendor != .openRouter,
              streamUsage ?? (vendor != .custom && vendor != .huggingFace && vendor != .mistral && vendor != .groq) else { return }
        var options = body["stream_options"] as? [String: Any] ?? [:]
        options["include_usage"] = true
        body["stream_options"] = options
    }
}
