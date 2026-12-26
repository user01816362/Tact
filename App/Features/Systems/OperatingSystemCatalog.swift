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
              candidate.scheme == "https", candidate.host == host,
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
}

enum OperatingSystemRepositorySearch {
    private static let pageLimit = 20

    private struct Page: Decodable {
        let results: [Repository]
        let next: String?
    }

    private struct Repository: Decodable {
        let repoName: String
        let shortDescription: String?
        let isOfficial: Bool

        enum CodingKeys: String, CodingKey {
            case repoName = "repo_name"
            case shortDescription = "short_description"
            case isOfficial = "is_official"
        }
    }

    static func search(query: String) async throws -> [RegistryImageSource] {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return [] }
        var components = URLComponents(string: "https://hub.docker.com/v2/search/repositories/")!
        components.queryItems = [
            URLQueryItem(name: "query", value: value),
            URLQueryItem(name: "is_official", value: "true"),
            URLQueryItem(name: "page_size", value: "100")
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        var pageURL = url
        var discovered: [RegistryImageSource] = []
        for _ in 0..<pageLimit {
            var request = URLRequest(url: pageURL)
            request.timeoutInterval = 20
            request.setValue("Tact/1.0 (iOS; official image discovery)", forHTTPHeaderField: "User-Agent")
            let page: Page = try await RegistryHTTP.decode(request, as: Page.self)
            discovered.append(contentsOf: page.results.compactMap { item -> RegistryImageSource? in
                guard item.isOfficial else { return nil }
                return RegistryImageSource.create(
                    registry: .dockerHub,
                    repository: item.repoName,
                    detail: item.shortDescription ?? "Official image repository"
                )
            })
            guard let next = page.next else { break }
            guard let nextURL = RegistryHTTP.validatedPageURL(next, relativeTo: pageURL, host: "hub.docker.com", path: pageURL.path) else {
                throw URLError(.badURL)
            }
            pageURL = nextURL
        }
        var seen = Set<String>()
        return discovered.filter { seen.insert($0.id).inserted }
    }
}

struct RegistryVersion: Identifiable, Hashable, Sendable {
    let name: String
    let size: Int64?
    let updatedAt: Date?
    var id: String { name }

    var subtitle: String {
        var values: [String] = []
        if let size, size > 0 {
            values.append(size.formatted(.byteCount(style: .file)))
        }
        if let updatedAt {
            values.append(updatedAt.formatted(date: .abbreviated, time: .omitted))
        }
        return values.joined(separator: " · ")
    }
}

enum RegistryVersionCatalog {
    private static let pageLimit = 20

    private struct DockerHubPage: Decodable {
        let results: [DockerHubTag]
        let next: String?
    }

    private struct DockerHubTag: Decodable {
        let name: String
        let fullSize: Int64?
        let lastUpdated: String?
        let images: [DockerHubImage]?

        enum CodingKeys: String, CodingKey {
            case name
            case fullSize = "full_size"
            case lastUpdated = "last_updated"
            case images
        }
    }

    private struct DockerHubImage: Decodable {
        let architecture: String?
        let os: String?
        let size: Int64?
    }

    private struct RegistryTagPage: Decodable {
        let tags: [String]?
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

    static func fetch(for distribution: RegistryImageSource, search: String = "") async throws -> [RegistryVersion] {
        switch distribution.registry {
        case .dockerHub:
            return try await fetchDockerHub(distribution, search: search)
        case .ghcr:
            return try await fetchRegistry(distribution, search: search)
        }
    }

    private static func fetchDockerHub(_ distribution: RegistryImageSource, search: String) async throws -> [RegistryVersion] {
        let parts = distribution.repository.split(separator: "/")
        guard parts.count == 2 else { throw URLError(.badURL) }
        var components = URLComponents(string: "https://hub.docker.com")!
        components.path = "/v2/namespaces/\(parts[0])/repositories/\(parts[1])/tags"
        components.queryItems = [
            URLQueryItem(name: "page_size", value: "100"),
            URLQueryItem(name: "ordering", value: "last_updated")
        ]
        let cleanSearch = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanSearch.isEmpty {
            components.queryItems?.append(URLQueryItem(name: "name", value: cleanSearch))
        }
        guard let firstURL = components.url else { throw URLError(.badURL) }
        var pageURL = firstURL
        var entries: [DockerHubTag] = []
        for _ in 0..<pageLimit {
            var request = URLRequest(url: pageURL)
            request.timeoutInterval = 20
            request.setValue("Tact/1.0 (iOS; OCI image catalog)", forHTTPHeaderField: "User-Agent")
            let page: DockerHubPage = try await RegistryHTTP.decode(request, as: DockerHubPage.self)
            entries.append(contentsOf: page.results)
            guard let next = page.next else { break }
            guard let nextURL = RegistryHTTP.validatedPageURL(next, relativeTo: pageURL, host: "hub.docker.com", path: firstURL.path) else {
                throw URLError(.badURL)
            }
            pageURL = nextURL
        }
        let versions = entries.compactMap { entry -> RegistryVersion? in
            guard usableTag(entry.name) else { return nil }
            let arm64 = entry.images?.first { $0.os == "linux" && $0.architecture == "arm64" }
            if let images = entry.images, !images.isEmpty, arm64 == nil { return nil }
            return RegistryVersion(
                name: entry.name,
                size: arm64?.size ?? entry.fullSize,
                updatedAt: entry.lastUpdated.flatMap(parseDate)
            )
        }
        return sorted(Array(Dictionary(versions.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }).values))
    }

    private static func fetchRegistry(_ distribution: RegistryImageSource, search: String) async throws -> [RegistryVersion] {
        let token = try await bearerToken(for: distribution)
        guard let endpoint = distribution.registry.url(path: "/v2/\(distribution.repository)/tags/list") else {
            throw URLError(.badURL)
        }
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "n", value: "100")]
        guard let url = components.url else { throw URLError(.badURL) }
        var pageURL = url
        var names: [String] = []
        for _ in 0..<pageLimit {
            var request = URLRequest(url: pageURL)
            request.timeoutInterval = 20
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let page = try await RegistryHTTP.decodeWithLink(request, as: RegistryTagPage.self)
            names.append(contentsOf: page.value.tags ?? [])
            guard let next = page.next else { break }
            guard let nextURL = RegistryHTTP.validatedPageURL(next, relativeTo: pageURL, host: distribution.registry.host, path: url.path) else {
                throw URLError(.badURL)
            }
            pageURL = nextURL
        }
        let filter = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let versions = names.filter { usableTag($0) && (filter.isEmpty || $0.localizedCaseInsensitiveContains(filter)) }
            .map { RegistryVersion(name: $0, size: nil, updatedAt: nil) }
        return sorted(versions)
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

    private static func usableTag(_ name: String) -> Bool {
        name.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}/#) != nil
    }

    private static func sorted(_ versions: [RegistryVersion]) -> [RegistryVersion] {
        versions.sorted { lhs, rhs in
            let left = numericParts(lhs.name)
            let right = numericParts(rhs.name)
            if let left, let right {
                for (a, b) in zip(left, right) where a != b { return a > b }
                if left.count != right.count { return left.count > right.count }
            } else if left != nil {
                return true
            } else if right != nil {
                return false
            } else if lhs.updatedAt != rhs.updatedAt {
                return (lhs.updatedAt ?? .distantPast) > (rhs.updatedAt ?? .distantPast)
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private static func numericParts(_ tag: String) -> [Int]? {
        guard let match = tag.firstMatch(of: #/^\d+(?:\.\d+)*/#) else { return nil }
        let value = String(match.0).split(separator: ".").compactMap { Int($0) }
        return value.isEmpty ? nil : value
    }

    private static func parseDate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }
}
