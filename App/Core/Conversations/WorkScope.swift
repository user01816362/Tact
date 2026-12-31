import Foundation

struct WorkReceipt: Identifiable {
    let id = UUID()
    let date = Date()
    let conversation: UUID
    let task: UUID
    let status: String
}

// A summary keeps finished task IDs while it is open, even after the toolbar resets.
struct WorkScope {
    let running: Set<UUID>
    let pending: Set<UUID>
    let finished: [UUID: Set<UUID>]

    func includes(_ conversation: UUID) -> Bool {
        running.contains(conversation) || finished[conversation] != nil
    }

    func latestOnly(_ conversation: UUID) -> Bool {
        finished[conversation] == nil
    }

    func includes(_ conversation: UUID, task: UUID, latest: UUID?) -> Bool {
        if task == latest {
            if pending.contains(conversation) { return false }
            if running.contains(conversation) { return true }
        }
        return finished[conversation]?.contains(task) == true
    }
}
