import SwiftUI

struct BotInboxRow: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: BotInbox.Item

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                switch item {
                case .direct(let bot, _): AgentMark(agent: bot.identity, size: 48)
                case .group(let room): GroupMark(members: workspace.data.members(of: room))
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(item.name).font(.headline).lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        if case .group(let room) = item, room.deliveries?.contains(where: \.pending) == true {
                            Image(systemName: "tray.full.fill").font(.caption).accessibilityLabel("Pending delivery")
                        }
                        if item.pinned { Image(systemName: "pin.fill").font(.caption).accessibilityLabel("Pinned") }
                        if workspace.channels[item.id]?.active == true {
                            Image(systemName: "link").font(.caption).accessibilityLabel("Channel active")
                        }
                        Spacer()
                        if let date = item.latest, !typeSize.isAccessibilitySize {
                            Text(date, style: Calendar.current.isDateInToday(date) ? .time : .date)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    preview.font(.subheadline).lineLimit(typeSize.isAccessibilitySize ? 4 : 2).foregroundStyle(.secondary)
                    if let date = item.latest, typeSize.isAccessibilitySize {
                        Text(date, style: .date).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button(item.pinned ? String(localized: "Unpin") : String(localized: "Pin"), systemImage: item.pinned ? "pin.slash" : "pin") {
                switch item {
                case .direct(var bot, _):
                    bot.pinned.toggle()
                    workspace.saveBot(bot)
                case .group(let room): workspace.togglePin(room)
                }
            }
            .tint(.orange)
        }
        .swipeActions(allowsFullSwipe: false) {
            if case .direct(let bot, _) = item {
                Button(bot.paused ? String(localized: "Resume") : String(localized: "Pause"), systemImage: bot.paused ? "play" : "pause") {
                    var next = bot
                    next.paused.toggle()
                    workspace.saveBot(next)
                }
            }
        }
    }

    @ViewBuilder private var preview: some View {
        switch item {
        case .direct(let bot, let chat):
            if bot.paused { Label("Paused", systemImage: "pause.circle") }
            else if let chat, workspace.activeRun(chat.id) {
                if workspace.pendingReview(in: chat.id) != nil { Text("Approval needed") }
                else if (chat.id == workspace.running ? workspace.retry : workspace.parallelRetries[chat.id]) != nil { Text("Retrying…") }
                else { Text("Working…") }
            } else if let draft = workspace.drafts[bot.id] ?? workspace.drafts[chat?.id ?? bot.id] {
                Text("Draft · \(draft)")
            } else if let turn = chat?.turns.last {
                Text(verbatim: turn.failure.map(DisplayText.label) ?? (turn.reply.isEmpty ? turn.prompt : turn.reply))
            } else { Text(verbatim: bot.identity.instructions) }
        case .group(let room):
            if workspace.running == room.id {
                let status = workspace.retry == nil ? String(localized: "Working…") : String(localized: "Retrying…")
                Text("\(room.messages.last?.displaySpeaker ?? item.name) · \(status)")
            } else if let draft = workspace.groupDrafts[room.id], !draft.text.isEmpty {
                Text("Draft · \(draft.text)")
            } else if let last = room.messages.last {
                let content = last.body.isEmpty ? DisplayText.label(last.state) : last.body
                Text("\(last.displaySpeaker) · \(last.failure.map(DisplayText.label) ?? content)")
            } else {
                Text(workspace.data.members(of: room).map(\.name).joined(separator: ", "))
            }
        }
    }

    private func open() {
        switch item {
        case .direct(let bot, let chat):
            let session = workspace.drafts[bot.id] == nil || chat?.id == workspace.running ? chat?.id : nil
            workspace.botPath.append(.chat(bot.id, session: session))
        case .group(let room):
            workspace.botPath.append(.group(room.id))
        }
    }
}
