import SwiftUI

struct BotSessions: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @Binding var selection: UUID?

    var body: some View {
        ConversationHistory(chats: workspace.data.sessions(for: id)) { chat in
            selection = chat
        } removed: { chat in
            if selection == chat { selection = nil }
        }
    }
}
