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

    func read() throws -> String {
        guard server.authenticated else { return "" }
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data, let token = String(data: data, encoding: .utf8), !token.isEmpty
        else { throw MCPProtocol.Failure.secret }
        return token
    }

    func insert(_ token: String) throws {
        guard server.authenticated else { return }
        var request = query
        request[kSecValueData as String] = Data(token.utf8)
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
