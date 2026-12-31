import SwiftUI

struct HistoryView: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        ConversationHistory(chats: workspace.data.chats.filter {
            !$0.isBot && (!$0.turns.isEmpty || workspace.drafts[$0.id] != nil)
        }, open: workspace.openChat, removed: { _ in })
    }
}
