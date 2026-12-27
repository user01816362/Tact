import SwiftUI

struct TelegramBot: View {
    let agent: Agent
    @Environment(Workspace.self) private var workspace
    @State private var token = ""
    @State private var chat = ""
    @State private var groupID = ""
    @State private var listening = false
    @State private var status = ""
    @State private var retry: RetryNotice?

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
                if let notice = retry ?? (listening && status == "Working" ? workspace.retry : nil) {
                    RetryStatus(notice: notice)
                } else if listening || status.hasPrefix("Stopped") {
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
            let account = String(token.prefix(while: { $0.isNumber }))
            var offset = 0
            do {
                while !Task.isCancelled {
                    status = "Listening"
                    let updates: TelegramAPI.Batch = try await api.request(
                        "getUpdates", ["offset": offset, "timeout": 20], observe: { retry = $0 }
                    )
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
                        let route = BotRoute(account: account, sender: owner, chat: message.chat.id,
                                             endpoint: workspace.data.provider.endpoint)
                        while workspace.running != nil {
                            status = "Waiting for the current task"
                            try await Task.sleep(for: .milliseconds(500))
                        }
                        status = "Working"
                        guard let reply = try await workspace.botReply(
                            prompt, agent: agent, route: route, update: update.update_id
                        ) else { continue }
                        try Task.checkCancellation()
                        do {
                            let receipt: TelegramAPI.Receipt = try await api.request(
                                "sendMessage", ["chat_id": String(route.chat), "text": reply.text]
                            )
                            guard receipt.ok else { throw TelegramAPI.Error.delivery }
                            workspace.markDelivery(reply, status: "Sent")
                        } catch { throw TelegramAPI.Error.delivery }
                    }
                }
            } catch {
                if !Task.isCancelled {
                    retry = nil
                    if case TelegramAPI.Error.delivery = error {
                        status = "Stopped. Delivery is uncertain. Check the recipient’s chat before sending again."
                    } else {
                        status = "Stopped. Check the bot, provider and network before restarting."
                    }
                    listening = false
                }
            }
        }
    }
}
