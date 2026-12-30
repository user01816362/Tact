import CryptoKit
import Foundation

struct PluginLogin {
    let server: PluginAuthorization
    let client: String
    let state = UUID().uuidString
    private let verifier = UUID().uuidString + UUID().uuidString

    init(server: PluginAuthorization, client: String) {
        self.server = server
        self.client = client
    }

    var start: URL {
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return server.authorization.appending(queryItems: [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: client),
            URLQueryItem(name: "redirect_uri", value: PluginAuthorization.redirect),
            URLQueryItem(name: "resource", value: server.resource.absoluteString),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge)
        ])
    }

    func exchangeRequest(_ callback: URL) throws -> URLRequest {
        guard var parts = URLComponents(url: callback, resolvingAgainstBaseURL: false),
              let values = parts.queryItems else { throw MCPProtocol.Failure.denied }
        parts.query = nil
        let items = Dictionary(grouping: values, by: \.name)
        guard parts.string == PluginAuthorization.redirect, items["error"] == nil,
              items.values.allSatisfy({ $0.count == 1 }),
              items["state"]?.first?.value == state,
              items["iss"] == nil || items["iss"]?.first?.value == server.issuer,
              let code = items["code"]?.first?.value, !code.isEmpty else { throw MCPProtocol.Failure.denied }
        let fields = ["grant_type": "authorization_code", "code": code, "client_id": client,
                      "redirect_uri": PluginAuthorization.redirect, "resource": server.resource.absoluteString,
                      "code_verifier": verifier]
        var request = URLRequest(url: server.token)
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

    func finish(_ callback: URL) async throws -> String {
        let fields = try await PluginAuthorization.json(exchangeRequest(callback))
        guard (fields["token_type"] as? String)?.lowercased() == "bearer",
              let token = fields["access_token"] as? String, (1...8192).contains(token.utf8.count),
              token.utf8.allSatisfy({ (33...126).contains($0) }) else { throw MCPProtocol.Failure.denied }
        return token
    }
}
