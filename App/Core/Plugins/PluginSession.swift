import Foundation

// Stored only inside the existing per-profile, per-owner Keychain record.
struct PluginSession: Codable, Sendable {
    let access: String
    let refresh: String?
    let expires: Date?
    let client: String
    let endpoint: URL
    let resource: URL

    init(fields: [String: Any], client: String, endpoint: URL, resource: URL,
         previous: String? = nil, now: Date = Date()) throws {
        guard (fields["token_type"] as? String)?.lowercased() == "bearer",
              let access = fields["access_token"] as? String, (1...8192).contains(access.utf8.count),
              access.utf8.allSatisfy({ (33...126).contains($0) }),
              PluginServer.url(endpoint.absoluteString) != nil,
              endpoint.host == resource.host, endpoint.port == resource.port else { throw MCPProtocol.Failure.denied }
        let refresh = fields["refresh_token"] as? String ?? previous
        if let refresh, !(1...16384).contains(refresh.utf8.count) { throw MCPProtocol.Failure.invalid }
        self.access = access
        self.refresh = refresh
        self.client = client
        self.endpoint = endpoint
        self.resource = resource
        if let seconds = fields["expires_in"] as? Int {
            guard seconds > 0 else { throw MCPProtocol.Failure.denied }
            expires = now.addingTimeInterval(Double(seconds))
        } else { expires = nil }
    }

    func renewalRequest() throws -> URLRequest {
        guard let refresh, endpoint.host == resource.host, endpoint.port == resource.port,
              PluginServer.url(endpoint.absoluteString) != nil else { throw MCPProtocol.Failure.denied }
        return try Self.form(endpoint, ["grant_type": "refresh_token", "refresh_token": refresh,
                                       "client_id": client, "resource": resource.absoluteString])
    }

    func renew() async throws -> Self {
        let fields = try await PluginAuthorization.json(renewalRequest())
        return try Self(fields: fields, client: client, endpoint: endpoint, resource: resource, previous: refresh)
    }

    static func form(_ endpoint: URL, _ fields: [String: String]) throws -> URLRequest {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let pairs = try fields.map { key, value -> String in
            guard let escaped = value.addingPercentEncoding(withAllowedCharacters: .alphanumerics)
            else { throw MCPProtocol.Failure.invalid }
            return key + "=" + escaped
        }
        request.httpBody = Data(pairs.joined(separator: "&").utf8)
        return request
    }
}
