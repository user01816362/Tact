import Foundation
import Security

struct PluginCredential {
    let profile: UUID
    let owner: UUID
    let server: PluginServer

    private var query: [String: Any] {
        let account = [profile.uuidString, owner.uuidString, server.id.uuidString, server.endpoint].joined(separator: "|")
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "Tact.MCP",
                kSecAttrAccount as String: account]
    }

    private func stored() throws -> Data {
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, !data.isEmpty else { throw MCPProtocol.Failure.secret }
        return data
    }

    func read() throws -> String {
        guard server.authenticated else { return "" }
        let data = try stored()
        if data.first == 0 { return try JSONDecoder().decode(PluginSession.self, from: data.dropFirst()).access }
        guard let token = String(data: data, encoding: .utf8) else { throw MCPProtocol.Failure.secret }
        return token
    }

    @MainActor private static var refreshing = Set<UUID>()

    @MainActor func validToken() async throws -> String {
        guard server.authenticated else { return "" }
        let raw = try stored()
        guard raw.first == 0 else { return try read() }
        let session = try JSONDecoder().decode(PluginSession.self, from: raw.dropFirst())
        guard session.resource.absoluteString == server.endpoint else { throw MCPProtocol.Failure.secret }
        guard let expires = session.expires, expires.timeIntervalSinceNow < (session.refresh == nil ? 0 : 60)
        else { return session.access }
        guard session.refresh != nil else { throw MCPProtocol.Failure.denied }
        guard Self.refreshing.insert(server.id).inserted else { throw MCPProtocol.Failure.unavailable }
        defer { Self.refreshing.remove(server.id) }
        let next = try await session.renew()
        // Never restore a credential that was removed or replaced during the network call.
        guard try stored() == raw else { throw MCPProtocol.Failure.secret }
        let data = try Data([0]) + JSONEncoder().encode(next)
        guard SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary) == errSecSuccess
        else { throw MCPProtocol.Failure.secret }
        return next.access
    }

    func insert(_ token: String, session: PluginSession? = nil) throws {
        guard server.authenticated else { return }
        var request = query
        if let session {
            guard session.resource.absoluteString == server.endpoint, session.access == token else {
                throw MCPProtocol.Failure.secret
            }
            request[kSecValueData as String] = try Data([0]) + JSONEncoder().encode(session)
        } else {
            guard token.utf8.first != 0 else { throw MCPProtocol.Failure.secret }
            request[kSecValueData as String] = Data(token.utf8)
        }
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard !token.isEmpty, SecItemAdd(request as CFDictionary, nil) == errSecSuccess else {
            throw MCPProtocol.Failure.secret
        }
    }

    func remove() throws {
        guard server.authenticated else { return }
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw MCPProtocol.Failure.secret }
    }
}
