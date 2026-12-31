import SwiftUI

struct TurnDetailView: View {
    @Environment(Profiles.self) private var profiles
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let chatID: UUID
    let turnID: UUID

    var body: some View {
        if let chat = workspace.data.chats.first(where: { $0.id == chatID }),
           let turn = chat.turns.first(where: { $0.id == turnID }) {
            List {
                Section {
                    LabeledContent("Agent", value: chat.agent.name)
                    LabeledContent("Model", value: turn.model)
                    LabeledContent("Started", value: turn.date.formatted())
                    LabeledContent("Status", value: DisplayText.label(turn.activityStatus))
                    LabeledContent("Run ID", value: turn.id.uuidString)
                        .textSelection(.enabled)
                        .font(.footnote)
                }
                AssignmentTree(steps: turn.steps ?? [])
                ForEach(turn.steps ?? []) { step in
                    if let run = step.workflowRun, let name = step.workflowRepository,
                       let url = step.workflowURL {
                        Section("GitHub Actions") {
                            LabeledContent(name, value: String(run))
                            if workspace.repositories[chat.agent.id]?.name == name {
                                NavigationLink("Run details") {
                                    HostedRunView(owner: chat.agent.id, name: name, runID: run)
                                }
                            } else {
                                Text("Reconnect this repository for live status.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            Link("Open on GitHub", destination: url)
                        }
                    }
                }
                if turn.usage != nil {
                    Section("Reported tokens") { TokenRows(usage: turn.usage) }
                }
                Section("Request") {
                    if let ids = turn.imageIDs {
                        HStack {
                            ForEach(ids, id: \.self) { id in
                                SentPhoto(url: workspace.attachments.appending(path: id.uuidString + ".jpg"))
                            }
                        }
                    }
                    if !turn.prompt.isEmpty { Text(verbatim: turn.prompt).textSelection(.enabled) }
                }
                Section("Response") {
                    TurnResponse(turn: turn, storeID: chat.agent.id)
                    if !turn.reply.isEmpty {
                        CopyTextButton(value: turn.reply, title: "Copy response")
                    }
                }
                Section {
                    if workspace.running == chatID && chat.turns.last?.id == turnID {
                        Button("Stop", systemImage: "stop.fill") { workspace.stop() }
                    }
                    if let parallel = workspace.parallelReplies[chatID], chat.turns.last?.id == turnID {
                        Button("Stop", systemImage: "stop.fill") { parallel.cancel() }
                    }
                    if chat.isChannel {
                        NavigationLink("Open channel conversation") { ChannelTranscript(id: chatID) }
                    } else if let botID = chat.botID {
                        Button("Open bot chat", systemImage: "text.bubble") {
                            profiles.select(workspace.profile)
                            workspace.presentation = nil
                            dismiss()
                            workspace.botPath = [.chat(botID, session: chatID)]
                            workspace.tab = .bots
                        }
                    } else {
                        Button("Open chat", systemImage: "bubble.left") {
                            profiles.select(workspace.profile)
                            workspace.presentation = nil
                            dismiss()
                            workspace.openChat(chatID)
                        }
                    }
                }
            }
            .navigationTitle("Run details")
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Run unavailable", systemImage: "clock")
        }
    }
}

struct GroupTaskView: View {
    @Environment(Workspace.self) private var workspace
    let roomID: UUID
    let taskID: UUID
    var showsGroupLink = true

    var body: some View {
        if let room = workspace.data.rooms?.first(where: { $0.id == roomID }),
           room.messages.contains(where: { $0.task == taskID }) {
            let messages = room.messages.filter { $0.task == taskID }
            List {
                Section {
                    LabeledContent("Task ID", value: taskID.uuidString)
                        .font(.footnote)
                        .textSelection(.enabled)
                    if showsGroupLink {
                        NavigationLink("Open group") { GroupChat(id: roomID) }
                    }
                    if workspace.running == roomID && room.messages.last?.task == taskID {
                        Button("Stop", systemImage: "stop.fill") { workspace.stop() }
                    }
                }
                ForEach(messages) { message in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(message.displaySpeaker).font(.headline)
                        Text("\(DisplayText.label(message.state)) · \(message.date, style: .time)")
                            .font(.caption).foregroundStyle(.secondary)
                        if let failure = message.failure {
                            Label(DisplayText.label(failure), systemImage: "exclamationmark.circle").font(.subheadline)
                        } else if message.state == "Running", let retry = workspace.retry {
                            RetryStatus(notice: retry)
                        }
                        if message.author == nil {
                            Text(verbatim: message.body).textSelection(.enabled)
                        } else {
                            ReplyView(text: message.body, storeID: message.author ?? message.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(room.name)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Discussion unavailable", systemImage: "person.3")
        }
    }
}
