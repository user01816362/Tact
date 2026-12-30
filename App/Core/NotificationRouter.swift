import Foundation
import UserNotifications

final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    private let open: @MainActor @Sendable (ActivityRoute) -> Void

    init(open: @escaping @MainActor @Sendable (ActivityRoute) -> Void) {
        self.open = open
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        guard notification.request.content.userInfo["foreground"] as? Bool == true else { return [] }
        return [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let route = ActivityRoute(response.notification.request.identifier) else { return }
        await open(route)
    }
}

extension Workspace {
    func notificationRoute(approval: UUID?) -> ActivityRoute? {
        guard let running else { return nil }
        let turn = data.chats.first { $0.id == running }?.turns.last?.id
        let group = data.rooms?.first { $0.id == running }?.messages.last?.task
        guard let task = turn ?? group else { return nil }
        return ActivityRoute(profile: profile, conversation: running, task: task, approval: approval)
    }
}

extension Profiles {
    func open(_ route: ActivityRoute) {
        guard entries.contains(where: { $0.id == route.profile }) else { return }
        select(route.profile)
        let workspace = active
        workspace.tab = .activity
        workspace.presentation = nil
        workspace.activityRoute = nil
        if route.conversation == route.task, workspace.data.schedules?.contains(where: { $0.id == route.task }) == true {
            workspace.activityRoute = route
            return
        }
        if workspace.data.rooms?.contains(where: { room in
            room.id == route.conversation && room.deliveries?.contains(where: { $0.id == route.task }) == true
        }) == true {
            workspace.activityRoute = route
            return
        }
        guard workspace.data.activity(running: workspace.running, waiting: workspace.pendingReview(in: workspace.running) != nil)
            .contains(where: { $0.id == route.task && $0.conversationID == route.conversation }) else { return }
        workspace.activityRoute = route
        // An old notification may point to a different step of the same turn.
        if let approval = route.approval, let review = workspace.pendingReview(in: route.conversation),
           review.id == approval, workspace.activeRun(route.conversation),
           workspace.data.chats.first(where: { $0.id == route.conversation })?.turns.last?.id == route.task {
            workspace.presentation = .toolReview(review)
        }
    }
}
