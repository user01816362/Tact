import SwiftUI

struct GroupMessageRow: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent?
    let roomID: UUID
    let message: RoomMessage
    let lastInTask: Bool
    let parent: RoomMessage?
    let onReply: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool
    let onDetails: () -> Void
    let onOpenTask: () -> Void
    let onOpenParent: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                if message.delivery != nil {
                    Label(message.displaySpeaker, systemImage: "tray.and.arrow.down")
                        .font(.subheadline)
                    Spacer()
                } else if message.author == nil {
                    Spacer(minLength: 0)
                    if let names = message.recipientNames {
                        Text("To \(names.joined(separator: ", "))")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                } else {
                    if let agent { AgentMark(agent: agent, size: 30) }
                    Text(message.displaySpeaker).font(.headline)
                    Spacer(minLength: 8)
                }
                Text(message.date, style: .time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Menu {
                    Button("Reply", systemImage: "arrowshape.turn.up.left", action: onReply)
                    if message.author != nil {
                        if message.state == "Completed" { ReadReplyButton(id: message.id, text: message.body) }
                        Button("Regenerate", systemImage: "arrow.clockwise", action: onRetry)
                            .disabled(!canRetry || message.state == "Running")
                    }
                    if message.state == "Completed", message.delivery == nil {
                        PrivateAssignment(roomID: roomID, message: message)
                        ForwardMenu(source: roomID, message: message)
                    }
                    Button("Open task", systemImage: "text.bubble", action: onOpenTask)
                    Button("Copy message", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = message.body
                    }.disabled(message.body.isEmpty)
                    Button("Message details", systemImage: "info.circle", action: onDetails)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Actions for message from \(message.displaySpeaker)")
            }

            TeamReceipt(room: roomID, message: message, lastInTask: lastInTask, open: onOpenParent)
            if let parent {
                Button {
                    onOpenParent(parent.id)
                } label: {
                    Label("\(parent.displaySpeaker) · \(parent.body)", systemImage: "arrowshape.turn.up.left")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .buttonStyle(.plain)
            }

            if message.state == "Running", let retry = workspace.retry {
                RetryStatus(notice: retry)
            } else if message.state == "Running", let since = workspace.reasoningSince[roomID] {
                ReasoningProgress(since: since)
            } else if message.state != "Completed" {
                StatusLabel(
                    title: message.failure ?? message.state,
                    symbol: message.state == "Running" ? "hourglass" : "exclamationmark.circle"
                )
            }

            if message.author == nil {
                Text(verbatim: message.body)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if !message.body.isEmpty {
                ReplyView(text: message.body, storeID: message.author ?? message.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GroupMessageDetailsView: View {
    @Environment(\.dismiss) private var dismiss
    let roomID: UUID
    let message: RoomMessage

    var body: some View {
        NavigationStack {
            List {
                LabeledContent("Group", value: roomID.uuidString)
                LabeledContent("Task", value: message.task.uuidString)
                LabeledContent("Message", value: message.id.uuidString)
                MessageDeliveries(roomID: roomID, message: message)
                if let author = message.author { LabeledContent("Author", value: author.uuidString) }
                if let recipients = message.recipients {
                    ForEach(Array(recipients.enumerated()), id: \.offset) { index, id in
                        let names = message.recipientNames ?? []
                        LabeledContent(names.indices.contains(index) ? names[index] : String(localized: "Recipient"), value: id.uuidString)
                    }
                }
                if let parent = message.parent { LabeledContent(message.quoted == true ? String(localized: "Reply to") : String(localized: "Parent"), value: parent.uuidString) }
                if let retry = message.retryOf { LabeledContent("Retry of", value: retry.uuidString) }
                LabeledContent("Date", value: message.date.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("State", value: DisplayText.label(message.state))
                if let model = message.model { LabeledContent("Model", value: model) }
                if message.author != nil { TokenRows(usage: message.usage) }
                if let endpoint = message.endpoint { LabeledContent("Endpoint", value: endpoint) }
            }
            .listStyle(.insetGrouped)
            .textSelection(.enabled)
            .navigationTitle("Message details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
