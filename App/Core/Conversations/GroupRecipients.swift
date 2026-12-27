import Foundation

enum GroupRecipients {
    enum Issue: Error { case ambiguous, unavailable }

    static func resolve(_ text: String, selected: UUID?, members: [Agent]) throws -> [Agent] {
        if let selected {
            guard let member = members.first(where: { $0.id == selected }) else { throw Issue.unavailable }
            return [member]
        }
        var input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var recipients: [Agent] = []
        while input.hasPrefix("@") {
            let matches = members.filter { member in
                let prefix = "@" + member.name
                guard input.lowercased().hasPrefix(prefix.lowercased()) else { return false }
                guard let boundary = input.dropFirst(prefix.count).first else { return true }
                return boundary.isWhitespace || ",:".contains(boundary)
            }
            let length = matches.map(\.name.count).max()
            let longest = matches.filter { $0.name.count == length }
            guard let member = longest.first else { throw Issue.unavailable }
            guard longest.count == 1 else { throw Issue.ambiguous }
            if !recipients.contains(where: { $0.id == member.id }) { recipients.append(member) }
            input = String(input.dropFirst(member.name.count + 1).drop { $0.isWhitespace || ",:".contains($0) })
        }
        guard !members.isEmpty else { throw Issue.unavailable }
        return recipients.isEmpty ? members : recipients
    }
}
