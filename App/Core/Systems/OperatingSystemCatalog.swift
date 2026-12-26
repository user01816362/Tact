import Foundation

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
