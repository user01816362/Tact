import BackgroundTasks
import SwiftUI

@main
struct TactApp: App {
    @State private var profiles: Profiles

    init() {
        _ = PerformanceReports.shared
        TaskIndicator.finish(status: "Interrupted")
        let profiles = Profiles()
        IdentityQuery.profiles = profiles
        BackgroundPrompts.profiles = profiles
        _profiles = State(initialValue: profiles)
        OpenReviewIntent.open = { [weak profiles] in
            guard let profiles, profiles.active.presentation == nil else { return }
            let workspace = profiles.active
            if profiles.approvalCount == 1, let review = workspace.review {
                workspace.presentation = .toolReview(review)
            } else if profiles.approvalCount > 0 {
                workspace.presentation = .work
            } else {
                workspace.tab = .activity
            }
        }
        OpenRecentChatIntent.open = { [weak profiles] in
            guard let workspace = profiles?.active, workspace.presentation == nil else { return }
            let latest = workspace.data.chats.filter { !$0.isChannel && !$0.turns.isEmpty }.max {
                ($0.turns.last?.date ?? .distantPast) < ($1.turns.last?.date ?? .distantPast)
            }
            guard let latest else { workspace.tab = .chat; return }
            if let bot = latest.botID, workspace.data.bot(bot) != nil {
                workspace.tab = .bots
                workspace.botPath = [.chat(bot, session: latest.id)]
            } else { workspace.openChat(latest.id) }
        }
        OpenActivityIntent.open = { [weak profiles] in
            guard let workspace = profiles?.active else { return }
            if workspace.presentation == nil { workspace.tab = .activity }
        }
    }

    var body: some Scene {
        WindowGroup {
            WorkspaceView(profiles: profiles)
                .id(ObjectIdentifier(profiles.active))
                .tint(Color.primary)
                .onAppear { BackgroundPrompts.refresh() }
        }
        .backgroundTask(.appRefresh(BackgroundPrompts.identifier)) {
            await BackgroundPrompts.perform()
        }
    }
}
