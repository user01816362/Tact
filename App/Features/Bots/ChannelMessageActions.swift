import SwiftUI

struct ChannelMessageActions: View {
    @Environment(Workspace.self) private var workspace
    let chat: Conversation
    let turn: Turn
    @State private var action: TelegramAPI.Action?
    @State private var replacement = ""
    @State private var busy = false
    @State private var notice = ""

    var body: some View {
        if let route = chat.route, let connection = workspace.channels[chat.agent.id],
           connection.authorized(for: route) != nil, turn.status == "Completed" {
            Menu("Message actions", systemImage: "ellipsis.circle") {
                if turn.sourceMessageID != nil {
                    Button("Like incoming message", systemImage: "hand.thumbsup") { action = .like }
                    Button("Remove reaction", systemImage: "hand.thumbsdown") { action = .unlike }
                }
                if turn.receiptIDs?.count == 1 && turn.delivery == "Sent" {
                    Button("Edit sent reply", systemImage: "pencil") {
                        replacement = turn.editedDelivery ?? turn.reply
                        action = .edit
                    }
                    Button("Delete sent reply", systemImage: "trash", role: .destructive) { action = .delete }
                }
                Button("Send reply as text file", systemImage: "doc") { action = .document }
            }
            .disabled(busy)
            .sheet(item: $action) { choice in
                NavigationStack {
                    Form {
                        Section {
                            LabeledContent("Account", value: route.account)
                            LabeledContent("Destination", value: String(route.chat))
                            if let topic = route.topic { LabeledContent("Topic", value: String(topic)) }
                        } footer: {
                            Text("This changes the connected conversation. The original local transcript is retained.")
                        }
                        if choice == .edit {
                            TextField("Reply", text: $replacement, axis: .vertical)
                        } else if choice == .document {
                            Text(verbatim: turn.editedDelivery ?? turn.reply).textSelection(.enabled)
                        }
                    }
                    .navigationTitle(choice.rawValue)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { action = nil } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button(choice == .delete ? "Delete" : "Confirm", role: choice == .delete ? .destructive : nil) {
                                action = nil
                                apply(choice, to: route)
                            }
                            .disabled(busy || (choice == .edit && !(1...4000).contains(replacement.utf16.count)))
                        }
                    }
                }
            }
            if busy { ProgressView() }
            if !notice.isEmpty { Text(notice).font(.footnote) }
        }
    }

    private func apply(_ choice: TelegramAPI.Action, to route: BotRoute) {
        guard !busy, let api = workspace.channels[chat.agent.id]?.authorized(for: route) else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await api.perform(choice, route: route, turn: turn, replacement: replacement)
                if let i = workspace.data.chats.firstIndex(where: { $0.id == chat.id && $0.route == route }),
                   let j = workspace.data.chats[i].turns.firstIndex(where: { $0.id == turn.id }) {
                    if choice == .edit { workspace.data.chats[i].turns[j].editedDelivery = replacement }
                    if choice == .delete { workspace.data.chats[i].turns[j].delivery = "Removed from channel" }
                    workspace.save()
                }
                notice = "Confirmed by the channel."
            } catch { notice = "Action unconfirmed. Check the channel before trying again." }
        }
    }
}
