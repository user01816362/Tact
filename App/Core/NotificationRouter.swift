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

extension Archive {
    func containsDestination(_ route: ActivityRoute) -> Bool {
        if route.conversation == route.task, schedules?.contains(where: { $0.id == route.task }) == true {
            return true
        }
        if let room = rooms?.first(where: { $0.id == route.conversation }) {
            return room.deliveries?.contains(where: { $0.id == route.task }) == true ||
                room.messages.contains { $0.task == route.task }
        }
        return chats.first { $0.id == route.conversation }?.turns.contains {
            $0.id == route.task && $0.copiedFrom == nil
        } == true
    }
}

extension Profiles {
    func open(_ route: ActivityRoute) {
        // A stale notification must not switch profiles or dismiss a draft editor.
        guard let workspace = workspaces.first(where: { $0.profile == route.profile }) else { return }
        let host = workspace.ssh[route.conversation]?.id == route.task &&
            workspace.data.identity(for: route.conversation) != nil
        guard host || workspace.data.containsDestination(route) else { return }
        if route.approval != nil {
            guard let pending = workspace.pendingReviews.first(where: { $0.route == route }),
                  workspace.activeRun(route.conversation),
                  workspace.data.chats.first(where: { $0.id == route.conversation })?.turns.last?.id == route.task
            else { return }
            select(route.profile)
            workspace.presentation = .toolReview(pending.request)
            return
        }
        select(route.profile)
        workspace.tab = .activity
        workspace.presentation = nil
        workspace.activityRoute = route
    }
}
