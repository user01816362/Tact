import Foundation
import WidgetKit

extension Workspace {
    func publishSnapshot() {
        guard let url = RunSummary.url else { return }
        let snapshot = RunSummary(chats: data.chats.filter { !$0.turns.isEmpty }.count,
                                  groups: data.rooms?.count ?? 0,
                                  active: running != nil || !parallelReplies.isEmpty, waiting: review != nil, updated: .now)
        do {
            try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtection])
            WidgetCenter.shared.reloadTimelines(ofKind: "TactActivity")
        } catch { return }
    }
}
