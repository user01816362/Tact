import Foundation
import WidgetKit

extension Workspace {
    var activityCounts: ActivityCounts {
        let rooms = data.rooms ?? []
        return ActivityCounts(
            chats: data.chats.count { !$0.turns.isEmpty },
            groups: rooms.count,
            running: parallelReplies.count + (running == nil ? 0 : 1),
            approvals: pendingReviews.count,
            queued: data.chats.reduce(0) { $0 + ($1.followUps?.count ?? 0) },
            scheduled: data.schedules?.count { !$0.blocked && $0.date.timeIntervalSinceNow > -300 } ?? 0,
            inbox: rooms.reduce(0) { $0 + ($1.deliveries?.count(where: { $0.pending }) ?? 0) },
            terminals: terminals.count { !$0.ended }
        )
    }
}

extension Profiles {
    func widgetCounts(allProfiles: Bool) -> ActivityCounts {
        if !allProfiles { return active.activityCounts }
        return ActivityCounts.combined(workspaces.map(\.activityCounts))
    }

    func publishSnapshot(_ counts: ActivityCounts) {
        guard let url = RunSummary.url else { return }
        let snapshot = counts.summary(at: .now)
        do {
            try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtection])
            WidgetCenter.shared.reloadTimelines(ofKind: "TactActivity")
        } catch { return }
    }
}
