import Foundation

extension ImageRegistry {
    var host: String {
        switch self {
        case .dockerHub: "registry-1.docker.io"
        case .ghcr: "ghcr.io"
        }
    }

    func url(path: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        return components.url
    }
}

enum RegistryHTTP {
    struct PageResponse<Value: Decodable> {
        let value: Value
        let next: String?
    }

    static func decode<Value: Decodable>(_ request: URLRequest, as type: Value.Type) async throws -> Value {
        try await decodeWithLink(request, as: type).value
    }

    static func decodeWithLink<Value: Decodable>(
        _ request: URLRequest,
        as type: Value.Type
    ) async throws -> PageResponse<Value> {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode), response.url?.scheme == "https",
              response.url?.host == request.url?.host,
              data.count <= 8_388_608 else {
            throw URLError(.badServerResponse)
        }
        return PageResponse(value: try JSONDecoder().decode(type, from: data), next: nextLink(http.value(forHTTPHeaderField: "Link")))
    }

    static func validatedPageURL(_ value: String, relativeTo base: URL, host: String, path: String) -> URL? {
        guard let candidate = URL(string: value, relativeTo: base)?.absoluteURL,
              candidate.scheme == "https", candidate.host == host, candidate.port == base.port, candidate.fragment == nil,
              candidate.user == nil, candidate.password == nil, candidate.path == path else {
            return nil
        }
        return candidate
    }

    private static func nextLink(_ header: String?) -> String? {
        guard let header else { return nil }
        for item in header.split(separator: ",") {
            let parts = item.split(separator: ";", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, parts[1].contains("rel=\"next\"") else { continue }
            let target = parts[0].trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
            return target.isEmpty ? nil : target
        }
        return nil
    }

    private struct TokenResponse: Decodable {
        let token: String?
        let accessToken: String?

        enum CodingKeys: String, CodingKey {
            case token
            case accessToken = "access_token"
        }

        var value: String? { token ?? accessToken }
    }

    static func bearerToken(for distribution: RegistryImageSource) async throws -> String {
        var components: URLComponents
        switch distribution.registry {
        case .dockerHub:
            components = URLComponents(string: "https://auth.docker.io/token")!
            components.queryItems = [
                URLQueryItem(name: "service", value: "registry.docker.io"),
                URLQueryItem(name: "scope", value: "repository:\(distribution.repository):pull")
            ]
        case .ghcr:
            guard let endpoint = distribution.registry.url(path: "/token") else { throw URLError(.badURL) }
            components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
            components.queryItems = [
                URLQueryItem(name: "service", value: "ghcr.io"),
                URLQueryItem(name: "scope", value: "repository:\(distribution.repository):pull")
            ]
        }
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        let result: TokenResponse = try await RegistryHTTP.decode(request, as: TokenResponse.self)
        guard let token = result.value, !token.isEmpty else { throw URLError(.userAuthenticationRequired) }
        return token
    }
}
