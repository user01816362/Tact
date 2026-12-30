import AppIntents

struct TactShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenActivityIntent(), phrases: ["Show activity in \(.applicationName)"],
                    shortTitle: "Open activity", systemImageName: "clock")
    }
}
