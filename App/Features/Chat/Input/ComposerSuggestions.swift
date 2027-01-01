import SwiftUI

enum ChatCommand: String, CaseIterable {
    case access = "/access", model = "/model", plugins = "/plugins", compact = "/compact", new = "/new"

    var symbol: String {
        switch self {
        case .access: "hand.raised"
        case .model: "cpu"
        case .plugins: "puzzlepiece.extension"
        case .compact: "arrow.down.right.and.arrow.up.left"
        case .new: "square.and.pencil"
        }
    }
}

@MainActor
struct ComposerActions {
    let workspace: Workspace
    let agent: Agent
    let conversation: UUID?
    let draftKey: UUID

    func run(_ command: ChatCommand) {
        switch command {
        case .access:
            guard let owner = workspace.data.identity(for: agent.id) else { return }
            workspace.presentation = .access(owner)
        case .model:
            workspace.presentation = workspace.data.connections.isEmpty ? .providerSettings : .modelPicker(agent.id)
        case .plugins: workspace.presentation = .plugins(agent.id)
        case .compact:
            guard workspace.running == nil,
                  workspace.data.chats.first(where: { $0.id == conversation })?.compactThrough != nil else {
                workspace.issue = String(localized: "Finish two more replies before compacting, and resolve any pending recovery.")
                return
            }
            workspace.compact(conversation)
        case .new:
            guard workspace.images[draftKey]?.isEmpty != false else {
                workspace.issue = String(localized: "Remove photos before switching chats.")
                return
            }
            if workspace.data.bot(agent.id) != nil {
                workspace.botPath = [.chat(agent.id, session: nil)]
            } else if let current = workspace.pluginOwner(agent.id) { workspace.start(current) }
        }
        workspace.drafts[draftKey] = nil
    }

    func matches(_ text: String) -> [ChatBot] {
        guard text.hasPrefix("@") else { return [] }
        let query = text.dropFirst().lowercased()
        return (workspace.data.bots ?? []).filter { bot in
            let name = bot.identity.name.lowercased()
            return !bot.paused && bot.id != agent.id && (name.hasPrefix(query) || query.hasPrefix(name + " "))
        }.sorted { $0.identity.name.count > $1.identity.name.count }
    }

    func open(_ bot: ChatBot, text: String) {
        guard workspace.data.bot(bot.id)?.paused == false else { return }
        guard workspace.images[draftKey]?.isEmpty != false else {
            workspace.issue = String(localized: "Remove photos before switching chats.")
            return
        }
        let remainder = String(text.dropFirst(bot.identity.name.count + 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        if !remainder.isEmpty {
            guard workspace.drafts[bot.id] == nil, workspace.images[bot.id] == nil else {
                workspace.issue = String(localized: "This bot already has a draft. Open it in Bots first.")
                return
            }
            workspace.drafts[bot.id] = remainder
        }
        workspace.drafts[draftKey] = nil
        workspace.botPath = [.chat(bot.id, session: nil)]
        workspace.tab = .bots
    }
}

struct ComposerSuggestions: View {
    let actions: ComposerActions
    @Binding var text: String

    var body: some View {
        let commands = ChatCommand.allCases.filter { text.hasPrefix("/") && $0.rawValue.hasPrefix(text.lowercased()) }
        let bots = actions.matches(text)
        let skills = text.hasPrefix("/") ? actions.workspace.skills(for: actions.agent.id).filter {
            $0.enabled && ("/skill " + $0.current.name).hasPrefix(text.lowercased())
        } : []
        if !commands.isEmpty || !bots.isEmpty || !skills.isEmpty {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(commands, id: \.self) { command in
                        Button(command.rawValue, systemImage: command.symbol) { actions.run(command) }
                    }
                    ForEach(skills) { item in
                        Button("/skill " + item.current.name, systemImage: "book.closed") {
                            text = "/skill " + item.current.name + " "
                        }.accessibilityHint(item.current.summary)
                    }
                    ForEach(bots) { bot in
                        Button { actions.open(bot, text: text) } label: {
                            Text("Message privately")
                            AgentMark(agent: bot.identity, size: 22)
                            let name = bot.identity.name
                            let duplicate = bots.contains { $0.id != bot.id && $0.identity.name.caseInsensitiveCompare(name) == .orderedSame }
                            Text(verbatim: duplicate ? name + " · " + String(bot.id.uuidString.prefix(6)) : name)
                        }
                    }
                }
                .buttonStyle(.glass)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
    }
}
