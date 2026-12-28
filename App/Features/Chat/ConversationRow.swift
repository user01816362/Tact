import SwiftUI

struct ConversationRow: View {
    let chat: Conversation
    var draft: String?

    var body: some View {
        HStack(spacing: 12) {
            AgentMark(agent: chat.agent)
            VStack(alignment: .leading, spacing: 4) {
                Text(chat.turns.isEmpty ? String(localized: "New chat") : chat.title)
                    .font(.headline)
                    .lineLimit(2)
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
