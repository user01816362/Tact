import Foundation

/// Public OAuth clients only. The server cannot nominate another host to receive a code.
struct PluginAuthorization: Sendable {
    static let scheme = "com.user01816362.tact"
    static let redirect = scheme + ":/plugins/oauth"
    let resource: URL
    let issuer: String
    let authorization: URL
    let registration: URL
    let token: URL
    var supportsRefresh = false

    static func discover(_ address: String) async throws -> Self {
        guard let resource = PluginServer.url(address), let host = resource.host,
              resource.port == nil, !resource.path.contains(".."),
              let origin = URL(string: "https://" + host) else { throw MCPProtocol.Failure.unsupported }
        let metadata = origin.appending(path: ".well-known/oauth-protected-resource" + resource.path)
        let protected = try await json(URLRequest(url: metadata))
        guard protected["resource"] as? String == address,
              let servers = protected["authorization_servers"] as? [String],
              let issuer = servers.first(where: { $0 == origin.absoluteString || $0 == origin.absoluteString + "/" })
        else { throw MCPProtocol.Failure.unsupported }
        let fields = try await json(URLRequest(url: origin.appending(path: ".well-known/oauth-authorization-server")))
        guard fields["issuer"] as? String == issuer,
              (fields["code_challenge_methods_supported"] as? [String])?.contains("S256") == true,
              (fields["response_types_supported"] as? [String])?.contains("code") == true,
              (fields["token_endpoint_auth_methods_supported"] as? [String])?.contains("none") == true
        else { throw MCPProtocol.Failure.unsupported }
        func endpoint(_ key: String) throws -> URL {
            guard let raw = fields[key] as? String, let url = PluginServer.url(raw),
                  url.host == host, url.port == nil else { throw MCPProtocol.Failure.unsupported }
            return url
        }
        return try Self(resource: resource, issuer: issuer, authorization: endpoint("authorization_endpoint"),
                        registration: endpoint("registration_endpoint"), token: endpoint("token_endpoint"),
                        supportsRefresh: (fields["grant_types_supported"] as? [String])?.contains("refresh_token") == true)
    }

    func register() async throws -> String {
        var request = URLRequest(url: registration)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "client_name": "Tact", "redirect_uris": [Self.redirect], "token_endpoint_auth_method": "none",
            "grant_types": supportsRefresh ? ["authorization_code", "refresh_token"] : ["authorization_code"], "response_types": ["code"]
        ] as [String: Any])
        let result = try await Self.json(request)
        guard let client = result["client_id"] as? String, !client.isEmpty, client.utf8.count <= 1024,
              result["client_secret"] == nil else { throw MCPProtocol.Failure.unsupported }
        return client
    }

    static func json(_ request: URLRequest) async throws -> [String: Any] {
        try Task.checkCancellation()
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 25
        let session = URLSession(configuration: config, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              response.url == request.url else { throw MCPProtocol.Failure.denied }
        var body = Data()
        for try await byte in bytes {
            guard body.count < 262144 else { throw MCPProtocol.Failure.limit }
            body.append(byte)
        }
        guard let result = try JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            throw MCPProtocol.Failure.invalid
        }
        return result
    }
}
