import AppIntents
import Foundation

struct IdentityEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Workspace" }
    static let defaultQuery = IdentityQuery()
    let id: String
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    @MainActor func resolve() throws -> (Workspace, Identity) {
        guard let workspace = IdentityQuery.profiles?.active, workspace.presentation == nil,
              let agent = workspace.data.participants.first(where: { workspace.profile.uuidString + "/" + $0.id.uuidString == id }),
              let owner = workspace.data.identity(for: agent.id) else { throw ShortcutIssue() }
        return (workspace, owner)
    }
}

struct IdentityQuery: EntityQuery {
    @MainActor static weak var profiles: Profiles?

    func suggestedEntities() async throws -> [IdentityEntity] {
        await MainActor.run {
            guard let workspace = Self.profiles?.active else { return [] }
            return workspace.data.participants.map {
                IdentityEntity(id: workspace.profile.uuidString + "/" + $0.id.uuidString, name: $0.name)
            }
        }
    }

    func entities(for identifiers: [String]) async throws -> [IdentityEntity] {
        let available = try await suggestedEntities()
        return identifiers.compactMap { id in available.first { $0.id == id } }
    }
}

private struct ShortcutIssue: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "Check the active profile, connection and running tasks in Tact." }
}

struct OpenIdentityFilesIntent: AppIntent {
    static var title: LocalizedStringResource { "Open workspace files" }
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Workspace") var target: IdentityEntity
    static var parameterSummary: some ParameterSummary { Summary("Open files in \(\.$target)") }

    func perform() async throws -> some IntentResult {
        try await MainActor.run {
            let (workspace, owner) = try target.resolve()
            workspace.presentation = .files(owner)
        }
        return .result()
    }
}

struct StartPrivateRequestIntent: AppIntent {
    static var title: LocalizedStringResource { "Start private request" }
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Workspace") var target: IdentityEntity
    @Parameter(title: "Message") var message: String
    static var parameterSummary: some ParameterSummary { Summary("Send \(\.$message) to \(\.$target)") }

    func perform() async throws -> some IntentResult {
        let prompt = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...8192).contains(prompt.utf8.count) else { throw ShortcutIssue() }
        let provider = try await MainActor.run {
            let (workspace, owner) = try target.resolve()
            return workspace.data.provider(for: owner.id)
        }
        try await requestConfirmation(dialog: "Send a new message without tools using \(provider.displayName) and \(provider.model)?")
        try await MainActor.run {
            let (workspace, owner) = try target.resolve()
            guard workspace.running == nil, workspace.data.provider(for: owner.id) == provider,
                  var agent = owner.resolve(in: workspace.data), workspace.data.bot(owner.id)?.paused != true,
                  !provider.model.isEmpty, (try? provider.key().isEmpty) == false else { throw ShortcutIssue() }
            agent.access = .off
            let chat = Conversation(bot: owner.isBot, botID: owner.isBot ? owner.id : nil, agent: agent)
            guard workspace.run(prompt, in: chat, provider: provider) else { throw ShortcutIssue() }
            if owner.isBot {
                workspace.botPath = [.chat(owner.id, session: chat.id)]
                workspace.tab = .bots
            } else { workspace.openChat(chat.id) }
        }
        return .result()
    }
}
