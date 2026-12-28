import Foundation
import Observation

@MainActor @Observable final class ChannelSession {
    private static var owners = Set<Int64>()
    let owner: Int64
    let group: Int64?
    let documents: Bool
    private(set) var account: TelegramAPI.Identity.Account?
    private(set) var api: TelegramAPI?
    private(set) var status = ""
    private(set) var retry: RetryNotice?
    private var listener: Task<Void, Never>?
    var active: Bool { listener != nil }

    init(owner: Int64, group: Int64?, documents: Bool) {
        self.owner = owner
        self.group = group
        self.documents = documents
    }

    func start(workspace: Workspace, agent: Agent, token: String) {
        guard !active else { return }
        let service = TelegramAPI(token: token)
        status = "Checking account"
        let start = Int(Date.now.timeIntervalSince1970)
        let endpoint = workspace.data.provider(for: agent.id).endpoint
        // The bound listener owns this session until cancellation or failure clears the task.
        listener = Task { [self] in
            defer { clear() }
            do {
                let identity = try await service.identity()
                try Task.checkCancellation()
                guard Self.owners.insert(identity.id).inserted else {
                    status = "This account is already listening in Tact."
                    return
                }
                account = identity
                api = service
                var offset = 0
                while !Task.isCancelled {
                    status = "Listening"
                    let updates: TelegramAPI.Batch = try await service.request(
                        "getUpdates", ["offset": offset, "timeout": 20], observe: { self.retry = $0 }
                    )
                    for update in updates.result {
                        try Task.checkCancellation()
                        offset = update.update_id + 1
                        guard let message = update.message, message.date >= start,
                              var prompt = message.prompt(owner: owner, group: group, account: identity) else { continue }
                        if let file = message.document {
                            guard documents else { continue }
                            do {
                                prompt += "\n\n[Attached text]\n" + (try await service.read(file))
                            } catch TelegramAPI.Error.invalid {
                                workspace.notify("Skipped an unsupported channel attachment")
                                continue
                            }
                        }
                        let route = BotRoute(account: String(identity.id), sender: owner, chat: message.chat.id,
                                             endpoint: endpoint,
                                             topic: message.is_topic_message == true ? message.message_thread_id : nil)
                        while let active = workspace.task {
                            status = "Waiting for the current task"
                            await active.value
                            try Task.checkCancellation()
                        }
                        status = "Working"
                        guard let reply = try await workspace.botReply(
                            prompt, agent: agent, route: route, update: update.update_id, messageID: message.message_id
                        ) else { continue }
                        status = "Sending reply"
                        do {
                            try await BotDelivery.deliver(reply.text, record: { progress in
                                try workspace.markDelivery(reply, status: progress)
                            }) { part in
                                let sent = try await service.send(part, route: route, replyingTo: message.message_id)
                                try workspace.recordReceipt(reply, message: sent)
                            }
                            workspace.notify("Channel reply sent")
                        } catch {
                            workspace.notify("Check channel delivery")
                            throw error
                        }
                    }
                }
            } catch {
                if !Task.isCancelled { status = Self.explain(error) }
            }
        }
    }

    func stop() {
        listener?.cancel()
        clear()
        status = "Disconnected"
    }

    private func clear() {
        if let account { Self.owners.remove(account.id) }
        account = nil
        api = nil
        retry = nil
        listener = nil
    }

    func authorized(for route: BotRoute) -> TelegramAPI? {
        guard let account, route.account == String(account.id), route.sender == owner,
              route.chat == (group ?? owner), active else { return nil }
        return api
    }

    private static func explain(_ error: Error) -> String {
        switch error {
        case TelegramAPI.Error.webhook: "This account already has a webhook. Choose a dedicated account."
        case BotDelivery.Issue.tooLong: "Reply too long. Open channel history to send a document."
        case BotDelivery.Issue.unconfirmed: "Delivery uncertain. Check the recipient’s chat before resending."
        case Provider.Failure.storage: "Couldn’t save delivery progress. Check the recipient’s chat."
        case TelegramAPI.Error.invalid: "Invalid account or attachment. Check the token and document format."
        default: "Disconnected. Check the account, provider and network before restarting."
        }
    }
}
