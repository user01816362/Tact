import SwiftUI

struct ConversationRow: View {
    @Environment(Workspace.self) private var workspace
    let chat: Conversation
    var draft: String?

    var body: some View {
        HStack(spacing: 12) {
            AgentMark(agent: chat.agent)
            VStack(alignment: .leading, spacing: 4) {
                Text(chat.turns.isEmpty ? String(localized: "New chat") : chat.title)
                    .font(.headline)
                    .lineLimit(2)
                if chat.favorite == true || chat.pinned == true || chat.folder != nil {
                    HStack {
                        if chat.pinned == true { Image(systemName: "pin.fill").accessibilityLabel("Pinned") }
                        if chat.favorite == true { Image(systemName: "star.fill").accessibilityLabel("Favorite") }
                        if let folder = chat.folder { Label(folder, systemImage: "folder").lineLimit(1) }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                if workspace.pendingReview(in: chat.id) != nil {
                    Label("Approval needed", systemImage: "exclamationmark.circle.fill")
                        .font(.subheadline).foregroundStyle(.orange)
                } else if workspace.activeRun(chat.id) {
                    Label("In progress", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline)
                }
                if let draft {
                    Text("Draft · \(draft)")
                        .font(.subheadline)
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                }
                if let date = chat.turns.last?.date {
                    Text("\(chat.agent.name) · \(date, style: .relative)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(chat.agent.name).font(.caption)
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
