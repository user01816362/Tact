import Foundation

extension Provider {
    func models(token: String) async throws -> [ModelInfo] {
        let catalog = try ModelCatalog(provider: self)
        var results = [String: ModelInfo]()
        var seen = Set<String>()
        var cursor: String?
        var remainingBytes = 16_777_216
        repeat {
            try Task.checkCancellation()
            let request = try catalog.request(token: token, after: cursor)
            let data = try await NetworkClient.data(request, kind: .read)
            try Task.checkCancellation()
            guard data.count <= remainingBytes else { throw Failure.limit }
            remainingBytes -= data.count
            let page = try catalog.decode(data)
            for info in page.models where results[info.id] == nil { results[info.id] = info }
            cursor = page.next
            if let cursor {
                guard seen.insert(cursor).inserted, seen.count < 64 else { throw Failure.incomplete }
            }
        } while cursor != nil
        return results.values.sorted { $0.id < $1.id }
    }
}

struct ModelCatalog {
    struct Page {
        let models: [ModelInfo]
        let next: String?
    }

    let service: ProviderService
    private let url: URL

    init(provider: Provider) throws {
        guard let chat = provider.url, chat.path.hasSuffix("/chat/completions") else {
            throw Provider.Failure.configuration
        }
        service = provider.service
        let base = chat.deletingLastPathComponent().deletingLastPathComponent()
        switch service {
        case .gemini:
            // The native catalog exposes input limits and thinking support on the same host.
            url = base.deletingLastPathComponent().appending(path: "models")
        case .openRouter:
            url = base.appending(path: "models/user")
        default:
            url = base.appending(path: "models")
        }
    }

    func request(token: String, after cursor: String?) throws -> URLRequest {
        guard !token.isEmpty, token.rangeOfCharacter(from: .newlines) == nil else {
            throw Provider.Failure.configuration
        }
        // Only opaque cursors are accepted. A server-supplied next URL must never receive the key.
        var target = url
        if let cursor {
            let parameter: String = switch service {
            case .gemini: "pageToken"
            case .anthropic: "after_id"
            default: "after"
            }
            target = url.appending(queryItems: [URLQueryItem(name: parameter, value: cursor)])
        }
        var request = URLRequest(url: target, cachePolicy: .reloadIgnoringLocalCacheData)
        if service == .gemini {
            request.setValue(token, forHTTPHeaderField: "x-goog-api-key")
        } else {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        if service == .anthropic {
            request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        }
        return request
    }
}
