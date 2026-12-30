import ActivityKit
import UIKit

@MainActor
enum TaskIndicator {
    static func begin(_ turn: UUID) {
        guard UIApplication.shared.applicationState == .active,
              ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: TaskAttributes(turn: turn, started: Date()),
                                  content: content(false), pushType: nil)
    }

    private static func content(_ reviewing: Bool, result: String? = nil) -> ActivityContent<TaskAttributes.ContentState> {
        ActivityContent(state: .init(reviewing: reviewing, result: result), staleDate: Date().addingTimeInterval(900))
    }

    static func review(_ turn: UUID, waiting: Bool) {
        for activity in Activity<TaskAttributes>.activities where activity.attributes.turn == turn {
            Task { await activity.update(content(waiting)) }
        }
    }

    static func finish(_ turn: UUID? = nil, status: String) {
        for activity in Activity<TaskAttributes>.activities where turn == nil || activity.attributes.turn == turn {
            Task { await activity.end(content(false, result: status), dismissalPolicy: .after(Date().addingTimeInterval(20))) }
        }
    }
}
