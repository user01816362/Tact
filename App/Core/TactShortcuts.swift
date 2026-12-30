import AppIntents

struct TactShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenReviewIntent(), phrases: ["Review approvals in \(.applicationName)"],
                    shortTitle: "Review approvals", systemImageName: "hand.raised")
        AppShortcut(intent: OpenRecentChatIntent(), phrases: ["Open latest chat in \(.applicationName)"],
                    shortTitle: "Open latest chat", systemImageName: "bubble.left")
        AppShortcut(intent: OpenActivityIntent(), phrases: ["Show activity in \(.applicationName)"],
                    shortTitle: "Open activity", systemImageName: "clock")
    }
}
