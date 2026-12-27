import Foundation

struct TelegramAPI {
    let token: String
    enum Error: Swift.Error { case invalid, webhook }

    struct Identity: Decodable {
        struct Account: Decodable {
            let id: Int64
            let username: String?
            var active_usernames: [String]?

            var handles: [String] {
                var values = active_usernames ?? []
                if let username { values.insert(username, at: 0) }
                return values.filter { !$0.isEmpty }
            }
        }
        let result: Account
    }
    struct Webhook: Decodable {
        struct Info: Decodable { let url: String }
        let result: Info
    }

    struct Batch: Decodable {
        struct Update: Decodable {
            struct Message: Decodable {
                struct Chat: Decodable { let id: Int64; let type: String }
                struct Sender: Decodable { let id: Int64 }
                struct Original: Decodable { let from: Sender? }
                let from: Sender?
                let message_id: Int
                let message_thread_id: Int?
                let is_topic_message: Bool?
                let reply_to_message: Original?
                let chat: Chat
                struct Document: Decodable {
                    let file_id: String
                    let file_size: Int?
                }
                var document: Document?
                var caption: String?
                let text: String?
                let date: Int
            }
            let update_id: Int
            let message: Message?
        }
        let result: [Update]
    }
    struct Receipt: Decodable {
        struct Delivered: Decodable { let message_id: Int }
        let ok: Bool
        let result: Delivered
    }

    @MainActor
    func identity() async throws -> Identity.Account {
        let account: Identity = try await request("getMe", [:])
        let webhook: Webhook = try await request("getWebhookInfo", [:])
        guard webhook.result.url.isEmpty else { throw Error.webhook }
        return account.result
    }

    @MainActor
    func send(_ text: String, route: BotRoute, replyingTo id: Int) async throws -> Int {
        var fields: [String: Any] = ["chat_id": String(route.chat), "text": text,
                                     "reply_parameters": ["message_id": id]]
        if let topic = route.topic { fields["message_thread_id"] = topic }
        let receipt: Receipt = try await request("sendMessage", fields)
        guard receipt.ok else { throw BotDelivery.Issue.unconfirmed }
        return receipt.result.message_id
    }

    func endpoint(_ method: String, file: Bool = false) throws -> URL {
        let root = file ? "https://api.telegram.org/file/bot" : "https://api.telegram.org/bot"
        guard token.wholeMatch(of: #/[0-9]+:[a-zA-Z0-9_-]+/#) != nil,
              let url = URL(string: root + token + "/" + method) else { throw Error.invalid }
        return url
    }

    @MainActor
    func request<T: Decodable>(_ method: String, _ fields: [String: Any],
                               observe: RetryObserver? = nil) async throws -> T {
        var request = URLRequest(url: try endpoint(method))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: fields)
        let kind: RetryPolicy.Kind = ["getUpdates", "getMe", "getWebhookInfo", "getFile"].contains(method) ? .read : .delivery
        let data = try await NetworkClient.data(request, kind: kind, observe: observe)
        return try JSONDecoder().decode(T.self, from: data)
    }
}
