import CryptoKit
import Foundation

struct OpenRouterLogin: Sendable {
    private let verifier = UUID().uuidString + UUID().uuidString

    // The unguessable callback path binds the browser reply to this PKCE transaction.
    let callback = URL(string: "http://127.0.0.1:\(Int.random(in: 49152...65535))/oauth/\(UUID().uuidString)")!

    var browserURL: URL {
        start.appending(queryItems: [.init(name: "callback_url", value: callback.absoluteString)])
    }

    func returnedCode(_ input: String) -> String? {
        guard input.hasPrefix(callback.absoluteString + "?"), input.utf8.count < 8192,
              let parts = URLComponents(string: input, encodingInvalidCharacters: false), parts.fragment == nil,
              let items = parts.queryItems, !items.contains(where: { $0.name == "error" }) else { return nil }
        let codes = items.filter { $0.name == "code" }
        guard codes.count == 1, let code = codes[0].value, (try? request(code: code)) != nil else { return nil }
        return code
    }

    var start: URL {
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return URL(string: "https://openrouter.ai/auth")!.appending(queryItems: [
            .init(name: "code_challenge", value: challenge),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "key_label", value: "Tact")
        ])
    }

    func request(code: String) throws -> URLRequest {
        guard (1...2048).contains(code.utf8.count), code.utf8.allSatisfy({ (33...126).contains($0) })
        else { throw Provider.Failure.configuration }
        var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/auth/keys")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["code": code, "code_verifier": verifier, "code_challenge_method": "S256"])
        return request
    }

    func exchange(_ code: String) async throws -> String {
        struct Response: Decodable { let key: String }
        let data = try await NetworkClient.data(request(code: code), kind: .delivery)
        let key = try JSONDecoder().decode(Response.self, from: data).key
        guard (1...8192).contains(key.utf8.count), key.utf8.allSatisfy({ (33...126).contains($0) })
        else { throw Provider.Failure.incomplete }
        return key
    }
}
