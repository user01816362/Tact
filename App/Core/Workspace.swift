import SwiftUI

struct Agent: Identifiable, Codable, Hashable {
    var id = UUID()
    var access: Access?
    var name = "Tact"
    var instructions = "Answer directly. Distinguish facts from guesses. Never claim to have performed an action you cannot perform."
}

struct Turn: Identifiable, Codable {
    var id = UUID()
    let prompt: String
    let model: String
    var date = Date()
    var events: [String]?
    var reply = ""
    var status = "Running"
}

struct Conversation: Identifiable, Codable {
    var id = UUID()
    var bot: Bool?
    var agent: Agent
    var turns: [Turn] = []
    var title: String { turns.first.map { String($0.prompt.prefix(60)) } ?? "New chat" }
}

struct Archive: Codable {
    var agents = [Agent()]
    var chats: [Conversation] = []
    var provider = Provider()
    var notifications: Bool?
    var clearCache: Bool?
    var rooms: [BotRoom]?
    var sources: [ImageSource]?
    var registrySources: [RegistryImageSource]? = nil
}

enum WorkspacePresentation: Identifiable {
    case providerSettings
    case profileSettings
    case toolReview(ToolReview)

    var id: String {
        switch self {
        case .providerSettings: return "provider-settings"
        case .profileSettings: return "profile-settings"
        case .toolReview(let review): return "tool-review-\(review.id.uuidString)"
        }
    }
}

@MainActor @Observable final class Workspace {
    var data = Archive()
    var selected: UUID?
    var draft = ""
    var issue: String?
    var running: UUID?
    var review: ToolReview?
    var decision: CheckedContinuation<Bool, Never>?
    var presentation: WorkspacePresentation?
    var tab = 0
    var task: Task<Void, Never>?
    private var canSave = true
    let profile: UUID
    let documents: URL
    let root: URL
    private let file: URL
    var lastResult: String?
    var noticeName = ""

    init(profile: UUID) {
        self.profile = profile
        let legacy = profile == Profiles.original
        let base = legacy ? URL.applicationSupportDirectory : URL.applicationSupportDirectory.appending(path: "Profiles/\(profile.uuidString)")
        root = base
        documents = legacy ? URL.documentsDirectory : base.appending(path: "Library")
        file = base.appending(path: "Workspace.json")
        data.provider.namespace = legacy ? nil : profile
        do { try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true) }
        catch { issue = error.localizedDescription }
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            data = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: file))
            data.provider.namespace = legacy ? nil : profile
            selected = data.chats.first { $0.bot != true }?.id
            for i in (data.rooms ?? []).indices {
                if let j = data.rooms?[i].messages.indices.last, data.rooms?[i].messages[j].state == "Running" {
                    data.rooms?[i].messages[j].state = "Interrupted"
                }
            }
            for i in data.chats.indices where data.chats[i].turns.last?.status == "Running" {
                let j = data.chats[i].turns.count - 1
                data.chats[i].turns[j].status = "Interrupted"
            }
        } catch {
            canSave = false
            issue = "History could not be opened. Changes will be temporary to preserve the original."
        }
    }

    var chat: Conversation? { data.chats.first { $0.id == selected } }

    func save() {
        guard canSave else { return }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(data).write(to: file, options: [.atomic, .completeFileProtection])
        } catch { issue = error.localizedDescription }
    }

    func start(_ agent: Agent) {
        let chat = Conversation(agent: agent)
        data.chats.insert(chat, at: 0)
        selected = chat.id
        tab = 0
        draft = ""
    }

    func branch(_ turn: Turn, retry: Bool) {
        guard let chat, let index = chat.turns.firstIndex(where: { $0.id == turn.id }) else { return }
        var branch = Conversation(agent: chat.agent)
        branch.turns = chat.turns.prefix(index).map { original in
            var copy = original
            copy.id = UUID()
            return copy
        }
        data.chats.insert(branch, at: 0)
        selected = branch.id
        draft = turn.prompt
        if retry { send() }
    }

    func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, running == nil else { return }
        let provider = data.provider
        guard let key = try? provider.key(), !key.isEmpty else {
            presentation = .providerSettings
            return
        }
        if chat == nil { start(data.agents[0]) }
        guard let index = data.chats.firstIndex(where: { $0.id == selected }) else { return }
        var current = data.chats.remove(at: index)
        var messages = [["role": "system", "content": current.agent.instructions]]
        for turn in current.turns where turn.status == "Completed" {
            messages.append(["role": "user", "content": turn.prompt])
            messages.append(["role": "assistant", "content": turn.reply])
        }
        messages.append(["role": "user", "content": prompt])
        let turn = Turn(prompt: prompt, model: provider.model)
        current.turns.append(turn)
        data.chats.insert(current, at: 0)
        draft = ""
        running = current.id
        save()
        let id = current.id
        messages[0]["content"] = current.agent.instructions + "\nFor a bar chart use a fenced chart block with a JSON object mapping labels to numeric values."
        let agent = current.agent
        let history = messages
        task = Task {
            do {
                if (agent.access ?? .off) == .off {
                    try await provider.stream(history) { text in
                        await self.append(text, to: id)
                    }
                } else {
                    let reply = try await agentRun(provider: provider, history: history, agent: agent, conversation: id)
                    append(reply, to: id)
                }
                finish(Task.isCancelled ? "Stopped" : "Completed")
            } catch {
                finish(Task.isCancelled ? "Stopped" : "Failed")
                if !Task.isCancelled { issue = error.localizedDescription }
            }
        }
    }

    private func append(_ text: String, to id: UUID) {
        guard let i = data.chats.firstIndex(where: { $0.id == id }),
              let j = data.chats[i].turns.indices.last else { return }
        data.chats[i].turns[j].reply += text
    }

    func finish(_ status: String) {
        if let i = data.chats.firstIndex(where: { $0.id == running }),
           let j = data.chats[i].turns.indices.last {
            data.chats[i].turns[j].status = status
        }
        notify("Task " + status.lowercased())
        running = nil
        task = nil
        save()
    }

    func botReply(_ prompt: String, agent: Agent) async throws -> String {
        guard running == nil, let token = try? data.provider.key(), !token.isEmpty else {
            throw Provider.Failure.configuration
        }
        let oldSelection = selected
        let oldDraft = draft
        let oldTab = tab
        start(agent)
        data.chats[0].bot = true
        let target = selected
        draft = prompt
        send()
        selected = oldSelection
        draft = oldDraft
        tab = oldTab
        let job = task
        await withTaskCancellationHandler {
            await job?.value
        } onCancel: {
            job?.cancel()
            Task { @MainActor in
                if self.running == target { self.decide(false) }
            }
        }
        guard let result = data.chats.first(where: { $0.id == target })?.turns.last,
              result.status == "Completed" else { throw Provider.Failure.incomplete }
        return result.reply
    }

    func stop() { task?.cancel(); decide(false) }
}
