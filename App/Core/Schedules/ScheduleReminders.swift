import Foundation
import UserNotifications

extension Workspace {
    func refreshReminders() {
        for item in data.schedules ?? [] { updateReminder(item) }
    }

    func updateReminder(_ item: ScheduledPrompt) {
        let identifier = ActivityRoute(profile: profile, conversation: item.id, task: item.id).identifier
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
        guard data.notifications == true, data.scheduleAlerts == true,
              data.schedules?.contains(where: { $0.id == item.id && !$0.blocked && $0.paused != true }) == true,
              item.date.timeIntervalSinceNow > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = data.privateAlerts == true ? "Tact" : noticeName
        content.body = String(localized: "A scheduled message is due. Open Tact to check it.")
        content.threadIdentifier = profile.uuidString
        if data.alertSound != false { content.sound = .default }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, item.date.timeIntervalSinceNow), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request, withCompletionHandler: nil)
    }
}
