import Foundation

struct RegistryResults<Element: Sendable>: Sendable {
    let items: [Element]
    let partial: Bool
}

struct RegistryPages {
    private var visited: Set<URL>
    private let first: URL
    private(set) var current: URL

    init(_ url: URL) {
        first = url
        current = url
        visited = [url]
    }

    mutating func advance(_ link: String?) throws -> Bool {
        // Docker search terminates with an empty string. Tags terminate with null.
        guard let link = link?.trimmingCharacters(in: .whitespacesAndNewlines), !link.isEmpty else { return false }
        guard visited.count < 20, let host = first.host,
              let url = RegistryHTTP.validatedPageURL(link, relativeTo: current, host: host, path: first.path),
              visited.insert(url).inserted else { throw URLError(.cannotParseResponse) }
        current = url
        return true
    }
}

extension RegistryHTTP {
    static func collect<Item: Sendable>(
        from url: URL, load: (URL) async throws -> (items: [Item], next: String?)
    ) async throws -> RegistryResults<Item> {
        var pages = RegistryPages(url)
        var items = [Item]()
        do {
            while true {
                try Task.checkCancellation()
                let page = try await load(pages.current)
                items.append(contentsOf: page.items)
                guard try pages.advance(page.next) else { break }
            }
        } catch {
            try Task.checkCancellation()
            guard !items.isEmpty else { throw error }
            return RegistryResults(items: items, partial: true)
        }
        return RegistryResults(items: items, partial: false)
    }
}
