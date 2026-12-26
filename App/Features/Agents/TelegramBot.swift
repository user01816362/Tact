import SwiftUI

struct TelegramBot: View {
    let agent: Agent
    @Environment(Workspace.self) private var workspace
    @State private var token = ""
    @State private var chat = ""
    @State private var listening = false
    @State private var status = ""

    var body: some View {
        Form {
            Section("Telegram Bot API") {
                SecureField("Bot token", text: $token)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                TextField("Allowed private chat ID", text: $chat).keyboardType(.numberPad)
            }.disabled(listening)
            Section {
                Toggle("Listen while open", isOn: $listening)
                    .disabled(!listening && (token.isEmpty || (Int64(chat) ?? 0) <= 0 || workspace.running != nil))
                Text(status).foregroundStyle(.secondary)
            } footer: {
                Text("Use a dedicated bot without a webhook. Only new private messages from this ID are forwarded to your model. Answers are sent back automatically. Other updates are discarded. This session uses the agent’s current tool grants. Leave this screen to stop listening.")
            }
        }
        .navigationTitle("Telegram")
        .task(id: listening) {
            guard listening, let owner = Int64(chat) else { return }
            let api = TelegramAPI(token: token)
            let started = Int(Date.now.timeIntervalSince1970)
            var offset = 0
            do {
                while !Task.isCancelled {
                    status = "Listening"
                    let updates: TelegramAPI.Batch = try await api.request("getUpdates", ["offset": offset, "timeout": 20])
                    for update in updates.result {
                        try Task.checkCancellation()
                        offset = update.update_id + 1
                        guard let message = update.message, message.chat.id == owner,
                              message.chat.type == "private", message.date >= started,
                              let prompt = message.text else { continue }
                        guard workspace.running == nil else { throw TelegramAPI.Error.busy }
                        status = "Working"
                        let reply = try await workspace.botReply(prompt, agent: agent)
                        try Task.checkCancellation()
                        let _: TelegramAPI.Receipt = try await api.request("sendMessage", ["chat_id": String(owner), "text": String(reply.prefix(4000))])
                    }
                }
            } catch {
                if !Task.isCancelled {
                    status = "Stopped. Check the bot, provider and network before restarting."
                    listening = false
                }
            }
        }
    }
}

private struct TelegramAPI {
    let token: String
    enum Error: Swift.Error { case invalid, busy }
    struct Batch: Decodable {
        struct Update: Decodable {
            struct Message: Decodable {
                struct Chat: Decodable { let id: Int64; let type: String }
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
