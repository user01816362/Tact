import Foundation

enum ContextDisplay: String, Codable {
    case gauge, percentage, tokens
}

struct Archive: Codable {
    var skillFiles: [UUID]?
    var skills: [InstalledSkill]?
    var savedPages: [SavedPage]?
    var watches: [WorkflowWatch]?
    var budgets: [UUID: RunBudget]?
    var liveActivities: Bool?
    var favoriteModels: [String: Set<String>]?
    var recentModels: [String: [String]]?
    var defaultAgent: UUID?
    var skippedSetup: Bool?
    var parallelLimit: Int?
    var focusedChat: Bool?
    var contextDisplay: ContextDisplay?
    var agents = [Agent()]
    var bots: [ChatBot]?
    var chats: [Conversation] = []
    var provider = Provider()
    var providerOrder: ProviderOrder?
    var providerAdded: [String: Date]?
    var providerUsed: [String: Date]?
    var savedProviders: [Provider]?
    var modelChoices: [UUID: ModelChoice]?
    var dictationLocale: String?
    var replyVoice: String?
    var readReplies: Bool?
    var transcription: Transcription?
    var localModels: [Transcription]?
    var speechServices: [Transcription]?
    var schedules: [ScheduledPrompt]?
    var builds: [StudioBuild]?
    var notifications: Bool?
    var scheduleAlerts: Bool?
    var inboxAlerts: Bool?
    var approvalAlerts: Bool?
    var resultAlerts: Bool?
    var failureAlerts: Bool?
    var privateAlerts: Bool?
    var alertSound: Bool?
    var foregroundAlerts: Bool?
    var clearCache: Bool?
    var rooms: [BotRoom]?
    var sources: [ImageSource]?
    var registrySources: [RegistryImageSource]? = nil
}

extension Archive {
    var participants: [Agent] { agents + botIdentities }

    func bot(_ id: UUID) -> ChatBot? { bots?.first { $0.id == id } }

    func sessions(for id: UUID) -> [Conversation] {
        chats.filter { $0.botID == id && $0.agent.id == id && !$0.isChannel }
    }

    func members(of room: BotRoom) -> [Agent] {
        let all = botIdentities
        return room.members.compactMap { id in all.first { $0.id == id } }
    }

    func groupSpeakers(_ room: BotRoom, text: String, targets: [UUID]) throws -> [Agent] {
        guard members(of: room).count == room.members.count else { throw GroupRecipients.Issue.unavailable }
        let paused = Set((bots ?? []).filter(\.paused).map(\.id))
        return try GroupRecipients.resolve(text, selected: targets, members: members(of: room), paused: paused)
    }
}
