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

    nonisolated private static func content(_ reviewing: Bool, result: String? = nil) -> ActivityContent<TaskAttributes.ContentState> {
        ActivityContent(state: .init(reviewing: reviewing, result: result), staleDate: Date().addingTimeInterval(900))
    }

    static func review(_ turn: UUID, waiting: Bool) {
        Task.detached {
            for activity in Activity<TaskAttributes>.activities where activity.attributes.turn == turn {
                await activity.update(content(waiting))
            }
        }
    }

    static func finish(_ turn: UUID? = nil, status: String) {
        // Snapshot IDs so startup cleanup cannot end a new activity created after launch.
        let ids = Set(Activity<TaskAttributes>.activities.filter { turn == nil || $0.attributes.turn == turn }.map(\.id))
        guard !ids.isEmpty else { return }
        Task.detached {
            for activity in Activity<TaskAttributes>.activities where ids.contains(activity.id) {
                await activity.end(content(false, result: status), dismissalPolicy: .after(Date().addingTimeInterval(20)))
            }
        }
    }
}
