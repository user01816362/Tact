import Foundation

enum OperatingSystemRepositorySearch {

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

    static func search(query: String) async throws -> RegistryResults<RegistryImageSource> {
        let value = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return RegistryResults(items: [], partial: false) }
        var components = URLComponents(string: "https://hub.docker.com/v2/search/repositories/")!
        components.queryItems = [
            URLQueryItem(name: "query", value: value),
            URLQueryItem(name: "is_official", value: "true"),
            URLQueryItem(name: "page_size", value: "100")
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        let pages: RegistryResults<RegistryImageSource> = try await RegistryHTTP.collect(from: url) { pageURL in
            var request = URLRequest(url: pageURL)
            request.timeoutInterval = 20
            request.setValue("Tact/1.0 (iOS; official image discovery)", forHTTPHeaderField: "User-Agent")
            let page: Page = try await RegistryHTTP.decode(request, as: Page.self)
            return (page.results.compactMap { item -> RegistryImageSource? in
                guard item.isOfficial else { return nil }
                return RegistryImageSource.create(
                    registry: .dockerHub,
                    repository: item.repoName,
                    detail: item.shortDescription ?? "Official image repository"
                )
            }, page.next)
        }
        var seen = Set<String>()
        return RegistryResults(items: pages.items.filter { seen.insert($0.id).inserted }, partial: pages.partial)
    }
}
