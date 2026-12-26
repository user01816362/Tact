import SwiftUI

struct GroupChat: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    @State private var target: UUID?
    @State private var replyingTo: UUID?
    @State private var draft = ""
    @State private var rounds = 1
    @State private var detail: RoomMessage?

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == id }) {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        ForEach(room.messages) { message in
                            GroupMessageRow(
                                message: message,
                                parent: message.parent.flatMap { parent in room.messages.first { $0.id == parent } },
                                onReply: { replyingTo = message.id },
                                onRetry: {
                                    workspace.discuss(
                                        roomID: id,
                                        text: "",
                                        target: message.author,
                                        replyingTo: message.parent,
                                        retry: message.id,
                                        rounds: 1
                                    )
                                },
                                canRetry: workspace.running == nil,
                                onDetails: { detail = message },
                                onOpenParent: { parentID in
                                    withAnimation(.snappy) { reader.scrollTo(parentID, anchor: .center) }
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 18)
                    .tactContentWidth(880)
                }
                .defaultScrollAnchor(.bottom, for: .sizeChanges)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    GroupComposer(
                        room: room,
                        target: $target,
                        replyingTo: $replyingTo,
                        draft: $draft,
                        rounds: $rounds,
                        onSend: { send(to: room) }
                    )
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .background(.background)
                }
            }
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarOverflowMenu {
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .sheet(item: $detail) { message in
                GroupMessageDetailsView(roomID: id, message: message)
            }
        } else {
            ContentUnavailableView("Group unavailable", systemImage: "person.3")
        }
    }

    private func send(to room: BotRoom) {
        workspace.discuss(
            roomID: id,
            text: draft,
            target: target,
            replyingTo: replyingTo ?? room.messages.last?.id,
            retry: nil,
            rounds: rounds
        )
        if workspace.running == id {
            draft = ""
            replyingTo = nil
        }
    }
}

private struct GroupMessageRow: View {
    let message: RoomMessage
    let parent: RoomMessage?
    let onReply: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool
    let onDetails: () -> Void
    let onOpenParent: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(message.speaker)
                    .font(.headline)
                Text(message.date, style: .time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Menu {
                    Button("Reply", systemImage: "arrowshape.turn.up.left", action: onReply)
                    if message.author != nil {
                        Button("Regenerate", systemImage: "arrow.clockwise", action: onRetry)
                            .disabled(!canRetry || message.state == "Running")
                    }
                    Button("Message details", systemImage: "info.circle", action: onDetails)
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 32, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Actions for message from \(message.speaker)")
            }

            if let parent {
                Button {
                    onOpenParent(parent.id)
                } label: {
                    Label("\(parent.speaker) · \(parent.body)", systemImage: "arrowshape.turn.up.left")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .buttonStyle(.plain)
            }

            if message.state != "Completed" {
                StatusLabel(
                    title: message.state,
                    symbol: message.state == "Running" ? "hourglass" : "exclamationmark.circle"
                )
            }

            GroupMessageBody(content: message.body, isUser: message.author == nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GroupMessageBody: View {
    let content: String
    let isUser: Bool

    var body: some View {
        HStack(alignment: .top) {
            if isUser { Spacer(minLength: 36) }
            ReplyView(text: content)
                .padding(isUser ? 12 : 0)
                .frame(maxWidth: isUser ? 680 : .infinity, alignment: .leading)
                .background {
                    if isUser {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color(uiColor: .secondarySystemBackground))
                    }
                }
            if !isUser { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GroupComposer: View {
    @Environment(Workspace.self) private var workspace
    let room: BotRoom
    @Binding var target: UUID?
    @Binding var replyingTo: UUID?
    @Binding var draft: String
    @Binding var rounds: Int
    let onSend: () -> Void

    private var recipientName: String {
        guard let target else { return "Everyone" }
        return workspace.data.agents.first { $0.id == target }?.name ?? "Agent"
    }

    private var replySpeaker: String? {
        guard let replyingTo else { return nil }
        return room.messages.first { $0.id == replyingTo }?.speaker
    }

    var body: some View {
        @Bindable var workspace = workspace

        VStack(alignment: .leading, spacing: 10) {
            if let replySpeaker {
                HStack {
                    Label("Replying to \(replySpeaker)", systemImage: "arrowshape.turn.up.left")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel reply", systemImage: "xmark") {
                        replyingTo = nil
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }

            HStack(spacing: 16) {
                Menu {
                    Button("Everyone", systemImage: "person.3") { target = nil }
                    ForEach(workspace.data.agents.filter { room.members.contains($0.id) }) { agent in
                        Button(agent.name) { target = agent.id }
                    }
                } label: {
                    Label(recipientName, systemImage: "person.crop.circle")
                        .lineLimit(1)
                }
                .buttonStyle(.borderless)

                if target == nil {
                    Menu {
                        ForEach(1...3, id: \.self) { value in
                            Button("\(value) \(value == 1 ? "round" : "rounds")") { rounds = value }
                        }
                    } label: {
                        Text("\(rounds) \(rounds == 1 ? "round" : "rounds")")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                }
                Spacer(minLength: 0)
            }

            TextField("Message the group", text: $draft, axis: .vertical)
                .font(.body)
                .lineLimit(1...6)
                .textFieldStyle(.plain)
                .padding(.horizontal, 4)
                .padding(.vertical, 4)

            Divider()

            HStack {
                Spacer()
                if workspace.running == room.id {
                    Button("Stop", systemImage: "stop.fill") {
                        workspace.stop()
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button("Send", systemImage: "arrow.up") {
                        onSend()
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .disabled(workspace.running != nil || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(13)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
        .tactContentWidth(920)
    }
}

private struct GroupMessageDetailsView: View {
    let roomID: UUID
    let message: RoomMessage

    var body: some View {
        NavigationStack {
            List {
                LabeledContent("Group", value: roomID.uuidString)
                LabeledContent("Task", value: message.task.uuidString)
                LabeledContent("Message", value: message.id.uuidString)
                if let author = message.author { LabeledContent("Agent", value: author.uuidString) }
                if let parent = message.parent { LabeledContent("Reply to", value: parent.uuidString) }
                if let retry = message.retryOf { LabeledContent("Retry of", value: retry.uuidString) }
                LabeledContent("Date", value: message.date.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("State", value: message.state)
                if let model = message.model { LabeledContent("Model", value: model) }
                if let endpoint = message.endpoint { LabeledContent("Endpoint", value: endpoint) }
            }
            .listStyle(.insetGrouped)
            .textSelection(.enabled)
            .navigationTitle("Message details")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
