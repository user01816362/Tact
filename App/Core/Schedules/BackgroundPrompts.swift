import BackgroundTasks
import UIKit

@MainActor
enum BackgroundPrompts {
    static let identifier = "com.user01816362.Tact.prompts"
    static weak var profiles: Profiles?

    static func refresh() {
        guard UIApplication.shared.isProtectedDataAvailable, let profiles else { return }
        let scheduler = BGTaskScheduler.shared
        let now = Date()
        let dates = profiles.workspaces.flatMap { $0.data.schedules ?? [] }.compactMap { item -> Date? in
            guard item.background == true, item.paused != true, !item.blocked else { return nil }
            if now.timeIntervalSince(item.date) < item.window { return item.date }
            return item.next(after: now)?.date
        }
        let watching = profiles.workspaces.contains { workspace in
            workspace.watchedHosts.values.contains { $0.mode == .background }
        }
        guard let date = HostWatch.nextRefresh(prompt: dates.min(), backgroundEnabled: watching, now: now) else {
            scheduler.cancel(taskRequestWithIdentifier: identifier)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = max(date, now.addingTimeInterval(60))
        scheduler.submitTaskRequest(request) { error in
            guard error != nil else { return }
            Task { @MainActor in
                profiles.active.issue = String(localized: "Background refresh unavailable. Scheduled messages and host checks can still run while Tact is open.")
            }
        }
    }

    static func perform() async {
        // Keep complete file protection and Keychain lock requirements intact.
        guard UIApplication.shared.isProtectedDataAvailable else {
            let retry = BGAppRefreshTaskRequest(identifier: identifier)
            retry.earliestBeginDate = Date().addingTimeInterval(900)
            try? await BGTaskScheduler.shared.submitTaskRequest(retry)
            return
        }
        defer { refresh() }
        guard let profiles else { return }
        // Both paths inherit expiration. Neither waits for the other to start a network request.
        async let hosts: Void = checkHosts(profiles)
        await runPrompts(profiles)
        await hosts
    }

    private static func checkHosts(_ profiles: Profiles) async {
        for workspace in profiles.workspaces {
            guard !Task.isCancelled, UIApplication.shared.isProtectedDataAvailable else { return }
            await workspace.refreshWatchedHosts(background: true)
        }
    }

    private static func runPrompts(_ profiles: Profiles) async {
        for workspace in profiles.workspaces {
            guard !Task.isCancelled, UIApplication.shared.isProtectedDataAvailable else { return }
            guard workspace.running == nil else { continue }
            workspace.runDuePrompt(background: true)
            guard let task = workspace.task else { continue }
            // Capture just this run so expiration can't cancel a later interactive request.
            await withTaskCancellationHandler {
                await task.value
            } onCancel: { task.cancel() }
        }
    }
}
