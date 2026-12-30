import Foundation

extension Provider {
    static var presetEndpoints: [(name: String, endpoint: String)] {
        ProviderService.allCases.compactMap { service in
            guard let endpoint = service.endpoint else { return nil }
            return (service.rawValue, endpoint)
        }
    }

    var service: ProviderService {
        guard let url, url.port == nil || url.port == 443 else { return .custom }
        return ProviderService.allCases.first {
            guard let route = $0.endpoint.flatMap({ URL(string: $0) }) else { return false }
            return route.host == url.host?.lowercased() && route.path == url.path
        } ?? .custom
    }

    var displayName: String {
        if let label = name?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty { return label }
        return service == .custom ? url?.host ?? "" : service.rawValue
    }

    static func secureURL(_ value: String) -> URL? {
        guard let url = URL(string: value, encodingInvalidCharacters: false), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, (1...65535).contains(url.port ?? 443),
              !url.pathComponents.contains(".."), !url.pathComponents.contains(".") else { return nil }
        return url
    }

    // Normalize only during setup. Existing Keychain records and recovery checkpoints use the
    // exact previously saved endpoint, including custom proxy paths.
    static func chatEndpoint(_ input: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = secureURL(value),
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        parts.scheme = "https"
        parts.host = url.host?.lowercased()
        if parts.port == 443 { parts.port = nil }
        var path = parts.percentEncodedPath
        while path.hasSuffix("/") { path.removeLast() }
        if path.isEmpty {
            if parts.port == nil, let preset = presetEndpoints.first(where: {
                URL(string: $0.endpoint)?.host == parts.host
            }) { return preset.endpoint }
            path = "/v1"
        }
        if !path.hasSuffix("/chat/completions") { path += "/chat/completions" }
        parts.percentEncodedPath = path
        return parts.url?.absoluteString
    }
}

enum ProviderService: String, CaseIterable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
    case gemini = "Gemini"
    case groq = "Groq"
    case mistral = "Mistral"
    case huggingFace = "Hugging Face"
    case openRouter = "OpenRouter"
    case custom

    var endpoint: String? {
        switch self {
        case .openAI: "https://api.openai.com/v1/chat/completions"
        case .anthropic: "https://api.anthropic.com/v1/chat/completions"
        case .gemini: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions"
        case .groq: "https://api.groq.com/openai/v1/chat/completions"
        case .mistral: "https://api.mistral.ai/v1/chat/completions"
        case .huggingFace: "https://router.huggingface.co/v1/chat/completions"
        case .openRouter: "https://openrouter.ai/api/v1/chat/completions"
        case .custom: nil
        }
    }
}
