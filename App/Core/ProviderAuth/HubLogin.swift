import Foundation

enum HubLogin {
    struct Code: Decodable, Sendable {
        let device_code: String
        let user_code: String
        let verification_uri: URL
        let expires_in: Int
        let interval: Int?

        var valid: Bool {
            verification_uri.scheme == "https" && verification_uri.host == "huggingface.co" &&
            verification_uri.port == nil && verification_uri.user == nil && verification_uri.password == nil &&
            (1...3600).contains(expires_in) && (1...120).contains(interval ?? 5) &&
            (1...64).contains(user_code.count) && (1...4096).contains(device_code.utf8.count)
        }
    }

    private struct Result: Decodable {
        let access_token: String?
        let error: String?
        let token_type: String?
        let scope: String?
    }

    static func begin(client: String) async throws -> Code {
        guard client.wholeMatch(of: #/[A-Za-z0-9._-]{1,256}/#) != nil else { throw Provider.Failure.configuration }
        let request = try PluginSession.form(URL(string: "https://huggingface.co/oauth/device")!,
                                             ["client_id": client, "scope": "inference-api"])
        let bytes = try await NetworkClient.data(request, kind: .delivery)
        let code = try JSONDecoder().decode(Code.self, from: bytes)
        guard code.valid else { throw Provider.Failure.incomplete }
        return code
    }

    static func exchange(_ code: Code, client: String) async throws -> String {
        guard code.valid else { throw Provider.Failure.configuration }
        let request = try PluginSession.form(URL(string: "https://huggingface.co/oauth/token")!,
            ["client_id": client, "device_code": code.device_code, "grant_type": "urn:ietf:params:oauth:grant-type:device_code"])
        var seconds = code.interval ?? 5
        let deadline = ContinuousClock.now.advanced(by: .seconds(code.expires_in))
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(seconds))
            guard ContinuousClock.now < deadline else { break }
            let bytes = try await NetworkClient.deviceResponse(request)
            let reply = try JSONDecoder().decode(Result.self, from: bytes)
            if reply.error == "authorization_pending" { continue }
            if reply.error == "slow_down" { seconds += 5; continue }
            guard reply.error == nil, reply.token_type?.lowercased() == "bearer",
                  let token = reply.access_token, (1...8192).contains(token.utf8.count),
                  token.utf8.allSatisfy({ (33...126).contains($0) }),
                  reply.scope?.split(separator: " ").contains("inference-api") != false
            else { break }
            return token
        }
        throw Provider.Failure.credentials
    }
}
