import SwiftUI

struct ActivityView: View {
    @Environment(Workspace.self) private var workspace
    @Environment(Profiles.self) private var profiles
    @State private var filter: ActivityItem.Kind?

    var body: some View {
        @Bindable var workspace = workspace
        let items = workspace.data.activity(running: workspace.running, waiting: workspace.pendingReview(in: workspace.running) != nil)
        let parallel = items.filter { workspace.parallelReplies[$0.conversationID] != nil && $0.status == "Running" }
        let checkpoints = Set(workspace.data.chats.compactMap { chat -> UUID? in
            guard !chat.isChannel, let turn = chat.turns.last, turn.recovery != nil,
                  turn.status == "Failed" || turn.status == "Interrupted",
                  turn.steps?.contains(where: \.unconfirmed) != true else { return nil }
            return turn.id
        })
        let history = items.filter { !$0.isCurrent && $0.status != "Running" }
        let recoverable = history.filter { checkpoints.contains($0.id) }
        let recent = history.filter { !checkpoints.contains($0.id) && (filter == nil || $0.kind == filter) }
        let current = items.first(where: \.isCurrent)

        NavigationStack {
            List {
                if !workspace.pendingReviews.isEmpty {
                    Section {
                        ForEach(workspace.pendingReviews) { pending in
                            let review = pending.request
                            Button {
                                workspace.presentation = .toolReview(review)
                            } label: {
                                ReviewLabel(pending: pending)
                            }
                        }
                    } header: {
                        LabeledContent("Needs attention", value: workspace.pendingReviews.count.formatted())
                    }
                }
                if !recoverable.isEmpty {
                    Section {
                        ForEach(recoverable) { item in ActivityLink(item: item) }
                    } header: {
                        LabeledContent("Ready to resume", value: recoverable.count.formatted())
                    }
                }
                ActivityInbox(attention: true)
                if let current {
                    Section("In progress") {
                        ActivityLink(item: current)
                        if let progress = workspace.imageProgress[current.conversationID] {
                            ProgressView(DisplayText.label(progress))
                        }
                        if let retry = workspace.retry { RetryStatus(notice: retry) }
                    }
                }
                let queues = workspace.data.chats.filter { $0.followUps?.isEmpty == false }
                if !queues.isEmpty {
                    Section {
                        ForEach(queues) { chat in
                            NavigationLink { FollowUpQueue(id: chat.id) } label: {
                                LabeledContent(chat.agent.name, value: chat.title)
                                    .lineLimit(1)
                            }
                        }
                    } header: {
                        let count = queues.reduce(0) { $0 + ($1.followUps?.count ?? 0) }
                        LabeledContent("Queued messages", value: count.formatted())
                    }
                }
                if !parallel.isEmpty {
                    Section {
                        ForEach(parallel) { item in
                            ActivityLink(item: item)
                            if let progress = workspace.imageProgress[item.conversationID] {
                                ProgressView(DisplayText.label(progress))
                            }
                            if let retry = workspace.parallelRetries[item.conversationID] { RetryStatus(notice: retry) }
                        }
                    } header: {
                        LabeledContent("Parallel replies", value: parallel.count.formatted())
                    }
                }
                if !workspace.terminals.isEmpty {
                    Section {
                        ForEach(workspace.terminals) { shell in TerminalLink(shell: shell) }
                    } header: {
                        LabeledContent("Terminals", value: workspace.terminals.count.formatted())
                    }
                }
                WorkflowWatches()
                ProfileWork()
                HostActivity()
                ActivityInbox(attention: false)
                BrowserActivity()
                SavedPages()
                if !recent.isEmpty {
                    Section(DisplayText.label(filter?.rawValue ?? "Recent")) {
                        ForEach(recent) { item in ActivityLink(item: item) }
                    }
                }
            }
            .overlay {
                if profiles.otherWork.isEmpty && !workspace.hasJobHosts && workspace.pendingReviews.isEmpty && workspace.data.savedPages?.isEmpty != false && workspace.data.watches?.isEmpty != false && workspace.activityCounts.inbox == 0 && workspace.data.schedules?.isEmpty != false &&
                    parallel.isEmpty && workspace.terminals.isEmpty && workspace.pages.isEmpty && current == nil && recent.isEmpty && recoverable.isEmpty &&
                    !workspace.data.chats.contains(where: { $0.followUps?.isEmpty == false }) {
                    if filter != nil {
                        ContentUnavailableView {
                            Label("No matching activity", systemImage: "line.3.horizontal.decrease.circle")
                        } actions: {
                            Button("Show all") { filter = nil }
                        }
                    } else {
                        ContentUnavailableView("No activity", systemImage: "clock",
                                               description: Text("Start a chat or group discussion to see it here."))
                    }
                }
            }
            .navigationDestination(item: $workspace.activityRoute) { route in
                if route.profile == workspace.profile, let login = workspace.ssh[route.conversation],
                   login.id == route.task, let owner = workspace.data.identity(for: route.conversation) {
                    HostJobs(owner: owner, login: login).id(login.id)
                } else if route.profile == workspace.profile,
                   let item = items.first(where: { $0.id == route.task && $0.conversationID == route.conversation }) {
                    ActivityDestination(item: item).environment(workspace)
                } else if route.profile == workspace.profile, route.conversation == route.task,
                          let prompt = workspace.data.schedules?.first(where: { $0.id == route.task }),
                          let owner = workspace.data.identity(for: prompt.owner) {
                    ScheduledPromptsView(owner: owner)
                } else if route.profile == workspace.profile, workspace.data.rooms?.contains(where: { room in
                    room.id == route.conversation && room.deliveries?.contains(where: { $0.id == route.task }) == true
                }) == true {
                    GroupInbox(id: route.conversation)
                }
            }
            .navigationTitle("Activity")
            .toolbar {
                WorkToolbar()
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        ReplyUsageView()
                    } label: {
                        Label("Reply usage", systemImage: "chart.bar")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Recent activity", selection: $filter) {
                            Text("All").tag(nil as ActivityItem.Kind?)
                            ForEach(ActivityItem.Kind.allCases, id: \.self) { kind in
                                Text(DisplayText.label(kind.rawValue)).tag(Optional(kind))
                            }
                        }
                    } label: {
                        Label("Filter recent activity", systemImage: filter == nil
                              ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                    }
                }
            }
            .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        }
    }
}

struct ActivityLink: View {
    @Environment(Workspace.self) private var workspace
    let item: ActivityItem

    private var symbol: String {
        switch item.kind {
        case .agent: "person"
        case .bot: "text.bubble"
        case .group: "person.3"
        }
    }

    var body: some View {
        NavigationLink {
            ActivityDestination(item: item).environment(workspace)
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.headline).lineLimit(2)
                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    Text("\(DisplayText.label(item.status)) · \(item.date, style: .relative)")
                        .font(.caption)
                        .foregroundStyle(item.isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                }
                .padding(.vertical, 4)
            } icon: {
                Image(systemName: symbol)
            }
        }
    }
}

private struct ActivityDestination: View {
    let item: ActivityItem

    var body: some View {
        if item.kind == .group {
            GroupTaskView(roomID: item.conversationID, taskID: item.id)
        } else {
            TurnDetailView(chatID: item.conversationID, turnID: item.id)
        }
    }
}
