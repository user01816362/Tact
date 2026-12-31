import SwiftUI

struct WorkSummary: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            WorkList(includeOthers: true)
                .navigationTitle("Task activity")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

struct WorkList: View {
    @Environment(Workspace.self) private var workspace
    @Environment(Profiles.self) private var profiles
    let includeOthers: Bool
    @State private var selected: ToolReview?
    @State private var seen: [UUID: Set<UUID>] = [:]

    var body: some View {
        let pending = Set(workspace.pendingReviews.map(\.conversation))
        let running = Set(workspace.parallelReplies.keys).union([workspace.running].compactMap { $0 })
            .subtracting(pending)
        let scope = WorkScope(running: running, pending: pending, finished: seen)
        let items = workspace.data.activity(running: workspace.running, waiting: false, scope: scope)
        let live = items.filter { running.contains($0.conversationID) && ($0.isCurrent || $0.status == "Running") }
        let activeIDs = Set(live.map(\.id))
        let finished = items.filter { !activeIDs.contains($0.id) && $0.status != "Running" }
        List {
            if !workspace.pendingReviews.isEmpty {
                Section("Needs attention") {
                    ForEach(workspace.pendingReviews) { pending in
                        Button { selected = pending.request } label: {
                            ReviewLabel(pending: pending)
                        }
                    }
                }
            }
            if includeOthers { ProfileWork() }
            if !live.isEmpty {
                Section("In progress") {
                    ForEach(live) { item in
                        if workspace.compacting == item.conversationID {
                            LabeledContent("Compacting context", value: item.detail)
                        } else {
                            ActivityLink(item: item)
                        }
                    }
                }
            }
            if !finished.isEmpty {
                Section("Recently finished") {
                    ForEach(finished) { item in ActivityLink(item: item) }
                }
            }
            HostActivity()
        }
        .overlay {
            if items.isEmpty && pending.isEmpty && !workspace.hasJobHosts && (!includeOthers || profiles.otherWork.isEmpty) {
                ContentUnavailableView("No active tasks", systemImage: "checkmark.circle")
            }
        }
        .onChange(of: workspace.recentWork.map(\.id), initial: true) {
            for receipt in workspace.recentWork {
                seen[receipt.conversation, default: []].insert(receipt.task)
            }
        }
        .onChange(of: workspace.pendingReviews.map(\.id)) {
            if let selected, !workspace.pendingReviews.contains(where: { $0.id == selected.id }) {
                self.selected = nil
            }
        }
        .sheet(item: $selected) { review in
            if workspace.pendingReviews.contains(where: { $0.id == review.id }) {
                ToolApprovalView(review: review) { decision in
                    workspace.resolve(review.id, with: decision)
                    selected = nil
                }
                .environment(workspace)
            }
        }
    }
}

struct ReviewLabel: View {
    @Environment(Workspace.self) private var workspace
    let pending: PendingReview

    var body: some View {
        let review = pending.request
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(review.agentName).font(.headline)
                if let chat = workspace.data.chats.first(where: { $0.id == pending.conversation }) {
                    Text(chat.title).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Text(DisplayText.label(review.step.title))
            }
        } icon: {
            Image(systemName: review.owner.isBot ? "text.bubble" : "person")
        }
    }
}
