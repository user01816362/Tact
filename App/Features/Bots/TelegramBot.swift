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
            Section("Channel credentials") {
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
                    .disabled(!listening && (token.isEmpty || (!groupID.isEmpty && (Int64(groupID) ?? 0) >= 0) || (Int64(chat) ?? 0) <= 0))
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
                Text("Use a dedicated bot without a webhook. Leave the group ID empty for private messages. In a group the allowed sender can use /tact, a leading @mention or a reply. Everyone there can see responses. This channel uses the same files and tool access as its owner.")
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
                status = "Checking account"
                let account = try await api.identity()
                while !Task.isCancelled {
                    status = "Listening as @\(account.username)"
                    let updates: TelegramAPI.Batch = try await api.request(
                        "getUpdates", ["offset": offset, "timeout": 20], observe: { retry = $0 }
                    )
                    for update in updates.result {
                        try Task.checkCancellation()
                        offset = update.update_id + 1
                        guard let message = update.message, message.date >= started,
                              let prompt = message.prompt(owner: owner, group: Int64(groupID), account: account) else { continue }
                        let route = BotRoute(account: String(account.id), sender: owner, chat: message.chat.id,
                                             endpoint: workspace.data.provider.endpoint,
                                             topic: message.is_topic_message == true ? message.message_thread_id : nil)
                        while let active = workspace.task {
                            status = "Waiting for the current task"
                            await active.value
                            try Task.checkCancellation()
                        }
                        status = "Working"
                        guard let reply = try await workspace.botReply(
                            prompt, agent: agent, route: route, update: update.update_id
                        ) else { continue }
                        status = "Sending reply"
                        try await BotDelivery.deliver(reply.text, record: { progress in
                            try workspace.markDelivery(reply, status: progress)
                        }) { part in
                            let sent = try await api.send(part, route: route, replyingTo: message.message_id)
                            try workspace.recordReceipt(reply, message: sent)
                        }
                    }
                }
            } catch {
                if !Task.isCancelled {
                    retry = nil
                    if case TelegramAPI.Error.webhook = error {
                        status = "Stopped. This account already has a webhook. Choose a dedicated account."
                    } else if case BotDelivery.Issue.tooLong = error {
                        status = "Stopped. The reply is too long to send. Copy it from the bot conversation."
                    } else if case Provider.Failure.storage = error {
                        status = "Stopped. Couldn’t save delivery progress. Check the recipient’s chat."
                    } else if case BotDelivery.Issue.unconfirmed = error {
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
