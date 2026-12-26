import SwiftUI

struct TelegramBot: View {
    let agent: Agent
    @Environment(Workspace.self) private var workspace
    @State private var token = ""
    @State private var chat = ""
    @State private var groupID = ""
    @State private var listening = false
    @State private var status = ""

    var body: some View {
        Form {
            Section("Bot credentials") {
                SecureField("Bot token", text: $token)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textContentType(.password)
                TextField("Allowed sender ID", text: $chat)
                    .keyboardType(.numberPad)
                TextField("Optional group ID", text: $groupID)
                    .keyboardType(.numbersAndPunctuation)
            }
            .disabled(listening)
            Section {
                Toggle("Listen while open", isOn: $listening)
                    .disabled(!listening && (token.isEmpty || (!groupID.isEmpty && (Int64(groupID) ?? 0) >= 0) || (Int64(chat) ?? 0) <= 0 || workspace.running != nil))
                if listening || status.hasPrefix("Stopped") {
                    Label(status.isEmpty ? "Starting listener" : status, systemImage: status == "Working" ? "hourglass" : "antenna.radiowaves.left.and.right")
                        .foregroundStyle(.secondary)
                } else {
                    Text("The listener runs only while this screen stays open.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Use a dedicated bot without a webhook. Leave the group ID empty for private messages. In a group, only /tact messages from the allowed sender are forwarded, and replies are visible to the group. Other updates are discarded. This connection uses the agent’s current tool permissions.")
            }
        }
        .navigationTitle("Messaging connection")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: listening) { _, active in
            if !active && !status.hasPrefix("Stopped") { status = "" }
        }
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
                        guard let message = update.message, message.from?.id == owner, message.date >= started,
                              let text = message.text else { continue }
                        let prompt: String
                        if groupID.isEmpty {
                            guard message.chat.type == "private", message.chat.id == owner else { continue }
                            prompt = text
                        } else {
                            guard message.chat.id == Int64(groupID), ["group", "supergroup"].contains(message.chat.type),
                                  text.hasPrefix("/tact ") else { continue }
                            prompt = String(text.dropFirst(6))
                        }
                        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
                        guard workspace.running == nil else { throw TelegramAPI.Error.busy }
                        status = "Working"
                        let reply = try await workspace.botReply(prompt, agent: agent)
                        try Task.checkCancellation()
                        let _: TelegramAPI.Receipt = try await api.request("sendMessage", ["chat_id": String(message.chat.id), "text": String(reply.prefix(4000))])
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
