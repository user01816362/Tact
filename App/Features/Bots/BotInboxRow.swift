import SwiftUI

struct BotInboxRow: View {
    @Environment(Workspace.self) private var workspace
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
                        Text(item.name).font(.headline).lineLimit(1)
                        if item.pinned { Image(systemName: "pin.fill").font(.caption).accessibilityLabel("Pinned") }
                        if workspace.channels[item.id]?.active == true {
                            Image(systemName: "link").font(.caption).accessibilityLabel("Channel active")
                        }
                        Spacer()
                        if let date = item.latest {
                            Text(date, style: Calendar.current.isDateInToday(date) ? .time : .date)
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    preview.font(.subheadline).lineLimit(2).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button(item.pinned ? "Unpin" : "Pin", systemImage: item.pinned ? "pin.slash" : "pin") {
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
                Button(bot.paused ? "Resume" : "Pause", systemImage: bot.paused ? "play" : "pause") {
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
            else if let chat, chat.id == workspace.running {
                Text(workspace.review != nil ? "Approval needed" : workspace.retry != nil ? "Retrying…" : "Working…")
            } else if let draft = workspace.drafts[bot.id] ?? workspace.drafts[chat?.id ?? bot.id] {
                Text("Draft · \(draft)")
            } else if let turn = chat?.turns.last {
                Text(verbatim: turn.failure ?? (turn.reply.isEmpty ? turn.prompt : turn.reply))
            } else { Text(verbatim: bot.identity.instructions) }
        case .group(let room):
            if workspace.running == room.id {
                Text("\(room.messages.last?.speaker ?? item.name) · \(workspace.retry == nil ? "Working…" : "Retrying…")")
            } else if let draft = workspace.groupDrafts[room.id], !draft.text.isEmpty {
                Text("Draft · \(draft.text)")
            } else if let last = room.messages.last {
                Text("\(last.speaker) · \(last.failure ?? (last.body.isEmpty ? last.state : last.body))")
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
