import Foundation

extension TelegramAPI.Batch.Update.Message {
    func prompt(owner: Int64, group: Int64?, account: TelegramAPI.Identity.Account) -> String? {
        guard from?.id == owner, let text = text ?? caption else { return nil }
        let content = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else { return nil }
        guard let group else { return chat.type == "private" && chat.id == owner ? content : nil }
        guard chat.id == group && ["group", "supergroup"].contains(chat.type) else { return nil }
        let commands = ["/tact"] + account.handles.flatMap { ["/tact@" + $0, "@" + $0] }
        for command in commands where content.lowercased().hasPrefix(command.lowercased()) {
            let remainder = content.dropFirst(command.count)
            guard let boundary = remainder.first, boundary.isWhitespace || ",:".contains(boundary) else { continue }
            let prompt = remainder.drop { $0.isWhitespace || ",:".contains($0) }
            return prompt.isEmpty ? nil : String(prompt)
        }
        return reply_to_message?.from?.id == account.id ? content : nil
    }
}
