import SwiftUI

struct BotInboxRow: View {
    @Environment(Workspace.self) private var workspace
    let bot: ChatBot
    let open: () -> Void

    var body: some View {
        let chat = workspace.data.sessions(for: bot.id).first
        let turn = chat?.turns.last
        Button(action: open) {
            HStack(spacing: 12) {
                AgentMark(agent: bot.identity, size: 48)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(bot.identity.name).font(.headline).lineLimit(1)
                        if bot.pinned { Image(systemName: "pin.fill").font(.caption).accessibilityLabel("Pinned") }
                        if workspace.channels[bot.id]?.active == true {
                            Image(systemName: "link").font(.caption).accessibilityLabel("Channel active")
                        }
                        Spacer()
                        if let date = turn?.date {
                            Text(date, format: .dateTime.hour().minute()).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Group {
                        if bot.paused { Label("Paused", systemImage: "pause.circle") }
                        else if let chat, chat.id == workspace.running {
                            Text(workspace.review != nil ? "Approval needed" : workspace.retry != nil ? "Retrying…" : "Working…")
                        } else if let draft = workspace.drafts[chat?.id ?? bot.id] { Text("Draft · \(draft)") }
                        else if let turn { Text(verbatim: turn.failure ?? (turn.reply.isEmpty ? turn.prompt : turn.reply)) }
                        else { Text(verbatim: bot.identity.instructions) }
                    }
                    .font(.subheadline)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button(bot.pinned ? "Unpin" : "Pin", systemImage: bot.pinned ? "pin.slash" : "pin") {
                var next = bot
                next.pinned.toggle()
                workspace.saveBot(next)
            }
            .tint(.orange)
        }
        .swipeActions(allowsFullSwipe: false) {
            Button(bot.paused ? "Resume" : "Pause", systemImage: bot.paused ? "play" : "pause") {
                var next = bot
                next.paused.toggle()
                workspace.saveBot(next)
            }
        }
    }
}
