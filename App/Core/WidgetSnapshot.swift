import Foundation
import WidgetKit

struct ActivityCounts: Equatable {
    let chats: Int
    let groups: Int
    let running: Int
    let approvals: Int
    let queued: Int
    let scheduled: Int
    let inbox: Int
    let terminals: Int
}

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

    func publishSnapshot() {
        guard let url = RunSummary.url else { return }
        let counts = activityCounts
        let snapshot = RunSummary(chats: counts.chats, groups: counts.groups, active: counts.running > 0,
                                  waiting: counts.approvals > 0, updated: .now, tasks: counts.running,
                                  approvals: counts.approvals, queued: counts.queued, scheduled: counts.scheduled,
                                  inbox: counts.inbox, terminals: counts.terminals)
        do {
            try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtection])
            WidgetCenter.shared.reloadTimelines(ofKind: "TactActivity")
        } catch { return }
    }
}
