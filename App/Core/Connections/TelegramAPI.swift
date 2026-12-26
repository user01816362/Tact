import Foundation

struct TelegramAPI {
    let token: String
    enum Error: Swift.Error { case invalid, busy }
    struct Batch: Decodable {
        struct Update: Decodable {
            struct Message: Decodable {
                struct Chat: Decodable { let id: Int64; let type: String }
                struct Sender: Decodable { let id: Int64 }
                let from: Sender?
                let chat: Chat
                let text: String?
                let date: Int
            }
            let update_id: Int
            let message: Message?
        }
        let result: [Update]
    }
    struct Receipt: Decodable { let ok: Bool }

    @MainActor
    func request<T: Decodable>(_ method: String, _ fields: [String: Any]) async throws -> T {
        guard token.wholeMatch(of: #/[0-9]+:[a-zA-Z0-9_-]+/#) != nil,
              let url = URL(string: "https://api.telegram.org/bot\(token)/\(method)") else { throw Error.invalid }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: fields)
        let session = URLSession(configuration: .ephemeral, delegate: DirectConnection(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Error.invalid }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
