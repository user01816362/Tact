import CryptoKit
import Foundation

struct OpenRouterLogin: Sendable {
    private let verifier = UUID().uuidString + UUID().uuidString

    // OpenRouter's manual-code flow avoids depending on a signed associated domain.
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
