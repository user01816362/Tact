import Foundation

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
        let token = try await RegistryHTTP.bearerToken(for: distribution)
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
        let versions = Set(names).filter { usableTag($0) && (filter.isEmpty || $0.localizedCaseInsensitiveContains(filter)) }
            .map { RegistryVersion(name: $0, size: nil, updatedAt: nil) }
        return sorted(versions)
    }

    static func usableTag(_ name: String) -> Bool {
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
