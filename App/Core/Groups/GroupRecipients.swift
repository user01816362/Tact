import Foundation

enum GroupRecipients {
    enum Issue: LocalizedError {
        case ambiguous, unavailable, conflict, empty

        var errorDescription: String? {
            switch self {
            case .ambiguous: "Several members share that name. Choose recipients using the group button."
            case .unavailable: "Check the recipient. A member is paused or missing."
            case .conflict: "The selected bots and @mentions differ. Clear the selection or change the mentions."
            case .empty: "Write a message after the mention."
            }
        }
    }

    static func rounds(_ requested: Int, count: Int) -> Int {
        count > 1 ? min(3, max(1, requested)) : 1
    }

    static func resolve(_ text: String, selected: [UUID], members: [Agent],
                        paused: Set<UUID> = []) throws -> [Agent] {
        // Resolve complete names before checking availability. A paused longer name must never
        // fall through to a shorter active name.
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
        if !recipients.isEmpty && input.isEmpty { throw Issue.empty }
        if !selected.isEmpty {
            if !recipients.isEmpty && Set(recipients.map(\.id)) != Set(selected) { throw Issue.conflict }
            guard Set(selected).count == selected.count else { throw Issue.ambiguous }
            recipients = try selected.map { id in
                guard let member = members.first(where: { $0.id == id }) else { throw Issue.unavailable }
                return member
            }
        }
        if recipients.isEmpty { recipients = members.filter { !paused.contains($0.id) } }
        guard !recipients.isEmpty, recipients.allSatisfy({ !paused.contains($0.id) }) else { throw Issue.unavailable }
        return recipients
    }
}
