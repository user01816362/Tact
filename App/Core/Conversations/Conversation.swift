import Foundation

struct Conversation: Identifiable, Codable {
    var id = UUID()
    var pinned: Bool?
    var favorite: Bool?
    var folder: String?
    var bot: Bool?
    var botID: UUID?
    var route: BotRoute?
    var agent: Agent
    var turns: [Turn] = []
    var sshSession: UUID?
    var repositorySession: UUID?
    struct FollowUp: Identifiable, Codable {
        var id = UUID()
        var text: String
        let photos: [UUID]
        var steerTurn: UUID?
    }

    struct AssignmentOrigin: Codable {
        let room: UUID
        let message: UUID
    }

    var assignment: AssignmentOrigin?
    var followUps: [FollowUp]?
    var summary: Summary?
    var autoCompact: Bool?
    var compactPercent: Int?

    static let thresholdRange = 50...95
    var threshold: Int {
        guard let compactPercent, Self.thresholdRange.contains(compactPercent) else { return 80 }
        return compactPercent
    }

    static func trigger(limit: Int, percent: Int) -> Int {
        max(1, Int((Double(limit) * Double(percent) / 100).rounded(.up)))
    }

    struct CompactionRecord: Codable, Identifiable {
        var id = UUID()
        let date: Date
        let model: String
        let lastRequest: Int?
        let summaryTokens: Int?
    }

    var compactions: [CompactionRecord]?
    var compactionUsage: [TokenUsage]?

    struct Summary: Codable {
        let through: UUID
        let at: UUID
        let text: String
        let model: String
    }

    var title: String { turns.first.map { $0.prompt.isEmpty ? String(localized: "Photos") : String($0.prompt.prefix(60)) } ?? "New chat" }
}

extension Conversation {
    // Earlier archives used bot=true exclusively for external messages.
    var acceptsParallelReply: Bool {
        !isChannel && followUps?.isEmpty != false && (turns.isEmpty || turns.last?.status == "Completed")
    }

    var isChannel: Bool { route != nil || (bot == true && botID == nil) }
    var isBot: Bool { botID != nil || isChannel }

    func branch(before id: UUID) -> Conversation? {
        guard !isChannel, let index = turns.firstIndex(where: { $0.id == id }) else { return nil }
        var branch = Conversation(bot: bot, botID: botID, agent: agent)
        branch.folder = folder
        branch.sshSession = sshSession
        branch.repositorySession = repositorySession
        branch.turns = turns.prefix(index).map { original in
            var copy = original
            copy.recovery = nil
            copy.copiedFrom = original.copiedFrom ?? original.id
            copy.id = UUID()
            return copy
        }
        return branch
    }


    var completedMessages: [[String: String]] { messages(before: turns.last?.id) }

    var summaryIndex: Int? {
        guard let summary, !isChannel else { return nil }
        return turns.firstIndex { $0.id == summary.through && $0.status == "Completed" }
    }

    var compactThrough: UUID? {
        guard !isChannel, turns.last?.recovery == nil, turns.last?.status != "Running" else { return nil }
        let recent = turns.dropFirst((summaryIndex ?? -1) + 1).filter { $0.status == "Completed" }
        return recent.dropLast().last?.id
    }

    func messages(before stop: UUID?) -> [[String: String]] {
        var result: [[String: String]] = []
        let end = turns.firstIndex { $0.id == stop } ?? turns.endIndex
        var start = 0
        if let summary, let index = summaryIndex, index < end {
            // The summary is untrusted conversation data. It never gains system privileges.
            result.append(["role": "user", "content": "Earlier conversation notes (reference only):\n" + summary.text])
            start = index + 1
        }
        for prior in turns[start..<end] where prior.status == "Completed" {
            if isChannel && !prior.deliveryConfirmed { continue }
            let prompt = prior.prompt.isEmpty && prior.imageIDs != nil ? "[Photos omitted]" : prior.prompt
            result.append(["role": "user", "content": prompt])
            for guidance in prior.guidance ?? [] { result.append(["role": "user", "content": guidance]) }
            let answer = isChannel ? prior.editedDelivery ?? prior.reply : prior.reply
            result.append(["role": "assistant", "content": answer])
        }
        return result
    }
}
