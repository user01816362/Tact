import Foundation

extension ModelCatalog {
    private typealias Fields = [String: Any]

    func decode(_ data: Data) throws -> Page {
        let isGemini = service == .gemini
        guard let root = try JSONSerialization.jsonObject(with: data) as? Fields,
              let rows = root[isGemini ? "models" : "data"] as? [Fields] else {
            throw Provider.Failure.incomplete
        }
        let cursor = root[isGemini ? "nextPageToken" : "last_id"] as? String
        let more = isGemini ? cursor?.isEmpty == false : root["has_more"] as? Bool == true
        if more && cursor?.isEmpty != false { throw Provider.Failure.incomplete }
        let models = rows.compactMap { row -> ModelInfo? in
            if isGemini { return gemini(row) }
            guard let id = clean(row["id"]), row["lifecycle"] as? String != "retired" else { return nil }
            if service == .groq, row["active"] as? Bool == false { return nil }
            if service == .mistral {
                let capabilities = row["capabilities"] as? Fields
                return ModelInfo(id: id, name: clean(row["name"]), contextLimit: limit(row["max_context_length"]),
                                 allowsImages: capabilities?["vision"] as? Bool, allowsTools: capabilities?["function_calling"] as? Bool,
                                 chatCompatible: capabilities?["completion_chat"] as? Bool)
            }
            if service == .huggingFace {
                var result = compatible(id: id, row: row)
                if result?.chatCompatible == nil, row["task"] as? String == "conversational" { result?.chatCompatible = true }
                return result
            }
            if service == .anthropic {
                let capabilities = row["capabilities"] as? Fields
                let image = capabilities?["image_input"] as? Fields
                // The compatibility endpoint ignores reasoning_effort even for native effort models.
                return ModelInfo(id: id, name: clean(row["display_name"]),
                                 contextLimit: limit(row["max_input_tokens"]),
                                 allowsImages: image?["supported"] as? Bool, allowsEffort: false, chatCompatible: true)
            }
            return compatible(id: id, row: row)
        }
        return Page(models: models, next: more ? cursor : nil)
    }

    private func gemini(_ row: Fields) -> ModelInfo? {
        guard let resource = clean(row["name"]), resource.hasPrefix("models/"),
              let id = clean(String(resource.dropFirst("models/".count))),
              let methods = row["supportedGenerationMethods"] as? [String],
              methods.contains("generateContent") else { return nil }
        let thinking = row["thinking"] as? Bool
        return ModelInfo(id: id, name: clean(row["displayName"]), contextLimit: limit(row["inputTokenLimit"]),
                         allowsEffort: thinking, chatCompatible: true)
    }

    private func compatible(id: String, row: Fields) -> ModelInfo? {
        let architecture = row["architecture"] as? Fields
        if let outputs = architecture?["output_modalities"] as? [String], !outputs.contains("text") { return nil }
        let endpoints = row["endpoints"] as? [String] ?? row["supported_endpoints"] as? [String]
        let chat = endpoints?.contains { $0 == "chat/completions" || $0.hasSuffix("/chat/completions") }
        if service == .openRouter && chat == false { return nil }
        let inputs = architecture?["input_modalities"] as? [String] ?? row["input_modalities"] as? [String]
        let parameters = row["supported_parameters"] as? [String]
        let thinking = row["reasoning"] as? Fields
        let advertised = thinking?["supported_efforts"] as? [String] ?? row["supported_reasoning_efforts"] as? [String]
        let common = parameters?.contains("reasoning_effort") == true
        let nested = parameters?.contains("reasoning") == true && (service == .openRouter || (service == .custom && !common && advertised != nil))
        let supports: Bool? = parameters.map { _ in common || nested }
        let mandatory = thinking?["mandatory"] as? Bool == true
        // A support flag alone does not say which levels a model accepts.
        let choices = Set((advertised ?? []).compactMap(clean))
        let order = ["none", "minimal", "low", "medium", "high", "xhigh", "max"]
        let efforts = choices.filter {
            supports != false && !(mandatory && $0 == "none") &&
                $0.wholeMatch(of: #/[a-zA-Z0-9_.-]{1,48}/#) != nil
        }.sorted {
            let a = order.firstIndex(of: $0) ?? order.count
            let b = order.firstIndex(of: $1) ?? order.count
            return a == b ? $0 < $1 : a < b
        }
        let context = ["context_length", "context_window", "context_window_size", "max_context_length",
                       "max_input_tokens", "inputTokenLimit"].lazy.compactMap { limit(row[$0]) }.first
        return ModelInfo(id: id, name: clean(row["name"]) ?? clean(row["display_name"]),
                         contextLimit: context, allowsImages: inputs?.contains("image"),
                         allowsTools: parameters?.contains("tools"), efforts: efforts,
                         allowsEffort: advertised == nil ? supports : !efforts.isEmpty, catalogLevels: true,
                         nestedReasoning: nested, chatCompatible: chat)
    }

    private func clean(_ input: Any?) -> String? {
        guard let value = (input as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty, value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        return value
    }

    private func limit(_ input: Any?) -> Int? {
        guard let value = input as? Int, value > 0, value <= Int(Int32.max) else { return nil }
        return value
    }
}
