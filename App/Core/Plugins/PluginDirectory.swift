import Foundation

// Registry results are suggestions. Only explicit discovery or sign-in contacts a listed tool server.
struct PluginDirectory {
    struct Entry: Identifiable, Sendable {
        let id: String
        let publisher: String
        let name: String
        let summary: String
        let icon: URL?
    }

    struct Page: Sendable {
        let entries: [Entry]
        let next: String?
    }

    static func search(_ query: String, cursor: String?) async throws -> Page {
        let address = URL(string: "https://registry.modelcontextprotocol.io/v0.1/servers")!
        var filters = [URLQueryItem(name: "version", value: "latest"),
                       URLQueryItem(name: "limit", value: "50")]
        if !query.isEmpty { filters.append(URLQueryItem(name: "search", value: query)) }
        if let cursor { filters.append(URLQueryItem(name: "cursor", value: cursor)) }
        let request = URLRequest(url: address.appending(queryItems: filters), cachePolicy: .reloadIgnoringLocalCacheData)
        let data = try await NetworkClient.data(request, kind: .read)
        try Task.checkCancellation()
        return try decode(data)
    }

    // A registry publisher must not be able to probe arbitrary hosts through search results.
    static func iconURL(_ value: String) -> URL? {
        guard let url = PluginServer.url(value), url.port == nil,
              ["raw.githubusercontent.com", "avatars.githubusercontent.com"].contains(url.host ?? "") else { return nil }
        return url
    }

    static func decode(_ data: Data) throws -> Page {
        typealias Fields = [String: Any]
        guard data.count <= 8_388_608, let root = try JSONSerialization.jsonObject(with: data) as? Fields,
              let listings = root["servers"] as? [Fields], listings.count <= 100 else { throw MCPProtocol.Failure.invalid }
        var seen = Set<String>()
        var entries = [Entry]()
        for listing in listings {
            guard let meta = listing["_meta"] as? Fields,
                  let official = meta["io.modelcontextprotocol.registry/official"] as? Fields,
                  official["status"] as? String == "active", official["isLatest"] as? Bool == true,
                  let server = listing["server"] as? Fields, let publisher = server["name"] as? String,
                  let remotes = server["remotes"] as? [Fields] else { continue }
            for remote in remotes where remote["type"] as? String == "streamable-http" {
                let headers = remote["headers"] as? [Fields] ?? []
                guard !headers.contains(where: {
                    $0["isRequired"] as? Bool == true && ($0["name"] as? String)?.lowercased() != "authorization"
                }), let address = remote["url"] as? String, PluginServer.url(address) != nil,
                   seen.insert(address).inserted else { continue }
                let title = server["title"] as? String ?? publisher
                let icons = server["icons"] as? [Fields] ?? []
                let icon = icons.compactMap { $0["src"] as? String }.compactMap(iconURL).first
                entries.append(Entry(id: address, publisher: publisher, name: String(title.prefix(80)),
                                     summary: String((server["description"] as? String ?? "").prefix(320)), icon: icon))
            }
        }
        let cursor = (root["metadata"] as? Fields)?["nextCursor"] as? String
        guard (cursor?.utf8.count ?? 0) <= 4096 else { throw MCPProtocol.Failure.invalid }
        return Page(entries: entries, next: cursor?.isEmpty == false ? cursor : nil)
    }
}
