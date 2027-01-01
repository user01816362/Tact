import SwiftUI

enum WorkspaceTab: Hashable {
    case chat, agents, bots, activity, library
}

enum WorkspacePresentation: Identifiable {
    case proxySignIn
    case work
    case chooseAgent
    case files(Identity)
    case identity(Identity)
    case access(Identity)
    case providerSettings
    case modelPicker(UUID)
    case plugins(UUID)
    case profileSettings
    case toolReview(ToolReview)

    var id: String {
        switch self {
        case .proxySignIn: return "proxy-sign-in"
        case .work: return "work"
        case .chooseAgent: return "choose-agent"
        case .access(let owner): return "permissions-\(owner.id)"
        case .files(let owner): return "files-" + owner.id.uuidString
        case .identity(let owner): return "identity-\(owner.id)"
        case .providerSettings: return "provider-settings"
        case .modelPicker(let id): return "model-\(id)"
        case .plugins(let id): return "plugins-\(id)"
        case .profileSettings: return "profile-settings"
        case .toolReview(let review): return "tool-review-\(review.id.uuidString)"
        }
    }
}

@MainActor @Observable final class Workspace {
    @ObservationIgnored private var skillStorage = SkillStorage()
    var data = Archive()
    var selected: UUID?
    var newAgentID: UUID?
    let speech = ReplySpeech()
    let proxyAccess = ProxyAccess()
    var repositories: [UUID: GitHubRepository] = [:]
    var terminals: [TerminalSession] = []
    var watchedHosts: [UUID: HostWatch] = [:]
    @ObservationIgnored var hostFeeds: [UUID: HostFeed] = [:]
    var hostRequests: [UUID: UUID] = [:]
    var hostSnapshots: [UUID: HostSnapshot] = [:]
    var ssh: [UUID: SSHLogin] = [:] {
        didSet {
            let previousCount = watchedHosts.count
            watchedHosts = watchedHosts.filter { ssh[$0.key]?.id == $0.value.login }
            if watchedHosts.count != previousCount { BackgroundPrompts.refresh() }
            hostSnapshots = hostSnapshots.filter { ssh[$0.key]?.id == $0.value.login }
            for shell in terminals where ssh[shell.owner]?.id != shell.loginID {
                closeTerminal(shell)
            }
        }
    }
    var pages: [UUID: BrowserSession] = [:]
    var channels: [UUID: ChannelSession] = [:]
    var botPath: [BotDestination] = []
    var pendingAssignments: [UUID: Conversation.AssignmentOrigin] = [:]
    var drafts: [UUID: String] = [:] {
        didSet {
            pendingAssignments = pendingAssignments.filter { drafts[$0.key]?.isEmpty == false }
        }
    }
    var groupDrafts: [UUID: GroupDraft] = [:]
    var images: [UUID: [ImageAttachment]] = [:]
    var compacting: UUID?
    var pendingCompactions: [UUID: UUID] = [:]
    var imageProgress: [UUID: String] = [:]
    var parallelRetries: [UUID: RetryNotice] = [:]
    var filesRevision = 0
    var issue: String?
    var activeSpeakers: Set<UUID> = []
    var queueAccess: [UUID: QueueAuthorization] = [:]
    var editingQueues: Set<UUID> = []
    var parallelReplies: [UUID: Task<Void, Never>] = [:]
    var recentWork: [WorkReceipt] = []
    var running: UUID?
    var reasoningSince: [UUID: Date] = [:]

    func reasoningObserver(_ id: UUID) -> @Sendable (Bool) async -> Void {
        { [weak self] active in
            await self?.setReasoning(active, id: id)
        }
    }

    private func setReasoning(_ active: Bool, id: UUID) {
        reasoningSince[id] = active ? .now : nil
    }

    var preparingTools: [UUID: Int] = [:]
    var retry: RetryNotice?
    var pendingReviews: [PendingReview] = []
    var presentation: WorkspacePresentation?
    var activityRoute: ActivityRoute?
    var tab: WorkspaceTab = .chat
    var task: Task<Void, Never>?
    private var canSave = true
    var canPersistProfile: Bool { canSave }
    let profile: UUID
    let documents: URL
    let root: URL
    private let file: URL
    var lastResult: String?
    var noticeName = ""

    init(profile: UUID) {
        self.profile = profile
        let legacy = profile == Profiles.original
        let restored = ProfileSnapshot.current(profile)
        let base = restored ?? (legacy ? URL.applicationSupportDirectory : URL.applicationSupportDirectory.appending(path: "Profiles/\(profile.uuidString)"))
        root = base
        documents = legacy && restored == nil ? URL.documentsDirectory : base.appending(path: "Library")
        file = base.appending(path: "Workspace.json")
        data.provider.namespace = legacy ? nil : profile
        do { try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true) }
        catch { issue = error.localizedDescription }
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            var opened = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: file))
            if let files = opened.skillFiles {
                opened.skills = try skillStorage.load(files, root: root)
                opened.skillFiles = nil
            }
            try opened.validateIdentities()
            data = opened
            try migrateBotFolders()
            data.provider.namespace = legacy ? nil : profile
            for i in (data.savedProviders ?? []).indices {
                data.savedProviders?[i].namespace = legacy ? nil : profile
            }
            if data.agents.isEmpty { data.agents = [Agent()] }
            data.chats.removeAll { $0.turns.isEmpty }
            selected = data.chats.first { !$0.isBot }?.id
            for i in (data.rooms ?? []).indices {
                if let j = data.rooms?[i].messages.indices.last, data.rooms?[i].messages[j].state == "Running" {
                    data.rooms?[i].messages[j].state = "Interrupted"
                }
            }
            for i in data.chats.indices where data.chats[i].turns.last?.status == "Running" {
                let j = data.chats[i].turns.count - 1
                data.chats[i].turns[j].status = "Interrupted"
                var steps = data.chats[i].turns[j].steps ?? []
                for index in steps.indices where steps[index].state.active {
                    steps[index].finish(.interrupted)
                }
                data.chats[i].turns[j].steps = steps
            }
        } catch {
            data = Archive()
            data.provider.namespace = legacy ? nil : profile
            canSave = false
            issue = "History could not be opened. Changes will be temporary to preserve the original."
        }
    }

    @discardableResult
    func save() -> Bool { save(changedSkill: nil) }

    func save(changedSkill: UUID?) -> Bool {
        guard canSave else { return false }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            var archive = data
            archive.skills = nil
            let destination = file
            try skillStorage.commit(data.skills ?? [], changed: changedSkill, root: root) { files in
                archive.skillFiles = files.isEmpty ? nil : files
                try JSONEncoder().encode(archive).write(to: destination, options: [.atomic, .completeFileProtection])
            }
            if !pages.isEmpty { closeRevokedPages() }
            return true
        } catch {
            issue = error.localizedDescription
            return false
        }
    }

    func finish(_ status: String) {
        var awaitingDelivery = false
        if let i = data.chats.firstIndex(where: { $0.id == running }),
           let j = data.chats[i].turns.indices.last {
            TaskIndicator.finish(data.chats[i].turns[j].id, status: status)
            data.chats[i].turns[j].status = status
            awaitingDelivery = status == "Completed" && data.chats[i].isChannel
            if awaitingDelivery { data.chats[i].turns[j].delivery = "Not sent" }
            if (status != "Failed" && status != "Interrupted") || data.chats[i].isChannel { data.chats[i].turns[j].recovery = nil }
        }
        if !awaitingDelivery {
            if let running { recordWork(in: running, status: status) }
            notify("Task " + status.lowercased())
        }
        if let running { preparingTools[running] = nil; reasoningSince[running] = nil }
        retry = nil
        activeSpeakers.removeAll()
        running = nil
        task = nil
        let saved = save()
        advanceQueues(after: status, saved: saved)
        if saved { drainCompactions() }
    }

    func stop() {
        task?.cancel()
        if review != nil { decide(.deny("")) }
    }
}
