import Foundation

extension TelegramAPI {
    enum Action: String, Identifiable {
        case edit = "Edit sent reply"
        case delete = "Delete sent reply"
        case like = "Like incoming message"
        case unlike = "Remove reaction"
        case document = "Send reply as text file"
        var id: String { rawValue }
    }

    private struct Acknowledgment: Decodable { let ok: Bool }

    @MainActor
    func perform(_ action: Action, route: BotRoute, turn: Turn, replacement: String) async throws {
        var fields: [String: Any] = ["chat_id": String(route.chat)]
        let method: String
        switch action {
        case .document:
            try await sendDocument(turn.editedDelivery ?? turn.reply, route: route)
            return
        case .like, .unlike:
            guard let id = turn.sourceMessageID else { throw Error.invalid }
            method = "setMessageReaction"
            fields["message_id"] = id
            fields["reaction"] = action == .like ? [["type": "emoji", "emoji": "👍"]] : []
        case .delete, .edit:
            guard let ids = turn.receiptIDs, ids.count == 1, turn.delivery == "Sent" else { throw Error.invalid }
            fields["message_id"] = ids[0]
            if action == .edit {
                guard (1...4000).contains(replacement.utf16.count) else { throw Error.invalid }
                method = "editMessageText"
                fields["text"] = replacement
            } else { method = "deleteMessage" }
        }
        let receipt: Acknowledgment = try await request(method, fields)
        guard receipt.ok else { throw BotDelivery.Issue.unconfirmed }
    }

    private struct Attachment: Decodable {
        struct File: Decodable { let file_path: String; let file_size: Int? }
        let result: File
    }

    @MainActor
    func read(_ document: Batch.Update.Message.Document) async throws -> String {
        guard let size = document.file_size, (1...64_000).contains(size) else { throw Error.invalid }
        let file: Attachment = try await request("getFile", ["file_id": document.file_id])
        let path = file.result.file_path
        guard file.result.file_size == size,
              path.wholeMatch(of: #/documents/[a-zA-Z0-9_-][a-zA-Z0-9_.-]*/#) != nil else { throw Error.invalid }
        let request = URLRequest(url: try endpoint(path, file: true))
        let body = try await NetworkClient.data(request, kind: .read)
        guard body.count == size, !body.contains(0), let text = String(data: body, encoding: .utf8) else {
            throw Error.invalid
        }
        return text
    }

    private func sendDocument(_ text: String, route: BotRoute) async throws {
        guard (1...16_777_216).contains(text.utf8.count) else { throw Error.invalid }
        var request = URLRequest(url: try endpoint("sendDocument"))
        request.httpMethod = "POST"
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        func field(_ name: String, _ value: String) -> String {
            "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n"
        }
        var body = field("chat_id", String(route.chat))
        if let topic = route.topic { body += field("message_thread_id", String(topic)) }
        body += "--\(boundary)\r\nContent-Disposition: form-data; name=\"document\"; filename=\"Reply.txt\"\r\n"
        body += "Content-Type: text/plain; charset=utf-8\r\n\r\n\(text)\r\n--\(boundary)--\r\n"
        request.httpBody = Data(body.utf8)
        let result = try await NetworkClient.data(request, kind: .delivery)
        let receipt = try JSONDecoder().decode(Receipt.self, from: result)
        guard receipt.ok else { throw BotDelivery.Issue.unconfirmed }
    }
}
