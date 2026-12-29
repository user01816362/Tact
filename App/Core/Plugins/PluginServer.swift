import Foundation

/// The archive contains only the actions the owner selected. Secrets live in Keychain.
struct PluginServer: Codable, Hashable, Identifiable, Sendable {
    struct Tool: Codable, Hashable, Identifiable, Sendable {
        let id: UUID
        let name: String
        let summary: String
        let schema: String

        var operation: String { "mcp_" + id.uuidString.lowercased() }

        func matches(_ other: Self) -> Bool {
            name == other.name && summary == other.summary && schema == other.schema
        }
    }

    static let maximumTools = 12
    static let maximumServers = 8
    let id: UUID
    let endpoint: String
    let authenticated: Bool
    var name: String
    var enabled = true
    var tools: [Tool]
    var icon: URL?

    var url: URL? { Self.url(endpoint) }

    static func url(_ address: String) -> URL? {
        guard address.utf8.count <= 2048,
              let url = URL(string: address, encodingInvalidCharacters: false),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true else { return nil }
        return url
    }

    static func canonicalArguments(_ text: String) -> Data? {
        guard text.utf8.count <= 32_768,
              let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { return nil }
        return try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    /// Restrict a conversation's snapshot to grants still present in the live identity.
    func restricted(by current: [Self]) -> Self? {
        guard enabled, url != nil, let live = current.first(where: { $0.id == id }),
              live.enabled, endpoint == live.endpoint, authenticated == live.authenticated else { return nil }
        var result = self
        result.tools = tools.filter { live.tools.contains($0) }
        return result.tools.isEmpty ? nil : result
    }
}
