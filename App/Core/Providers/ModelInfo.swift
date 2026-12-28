import Foundation

struct ModelInfo: Codable, Equatable, Identifiable, Sendable {
    let id: String
    var name: String?
    var contextLimit: Int?
    var allowsImages: Bool?
    var allowsTools: Bool?
    var efforts: [String] = []
    var allowsEffort: Bool?
}

extension Provider {
    var selectedModel: ModelInfo? { selection?.id == model ? selection : nil }

    var contextLimit: Int? {
        guard !model.isEmpty else { return nil }
        if let limit = selectedModel?.contextLimit, limit > 0 { return limit }
        if let limit = manualContextLimit, limit > 0 { return limit }
        return nil
    }

    // A provider-wide list of IDs cannot establish that a particular model supports effort.
    var canConfigureEffort: Bool {
        !model.isEmpty && (service == .openAI || service == .custom)
            && selectedModel?.allowsEffort != false && selectedModel?.efforts.isEmpty != false
    }

    var availableEfforts: [String] {
        guard !model.isEmpty, service != .anthropic, selectedModel?.allowsEffort != false else { return [] }
        if let values = selectedModel?.efforts, !values.isEmpty { return values }
        return canConfigureEffort && manualEffort == true ? Self.standardEfforts : []
    }

    static let standardEfforts = ["low", "medium", "high"]

    mutating func select(_ info: ModelInfo) {
        model = info.id
        selection = info
        if !canConfigureEffort { manualEffort = nil }
        if let effort, !availableEfforts.contains(effort) { self.effort = nil }
    }

    func applyOptions(to body: inout [String: Any]) {
        guard body["model"] as? String == model else { return }
        let vendor = service
        if let effort, availableEfforts.contains(effort) {
            if vendor == .openRouter {
                body["reasoning"] = ["effort": effort]
            } else {
                body["reasoning_effort"] = effort
            }
        }
        // OpenRouter sends usage automatically. Unknown servers may reject the optional field.
        guard body["stream"] as? Bool == true, vendor != .openRouter,
              streamUsage ?? (vendor != .custom) else { return }
        var options = body["stream_options"] as? [String: Any] ?? [:]
        options["include_usage"] = true
        body["stream_options"] = options
    }
}
