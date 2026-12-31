import Foundation

struct HostWatch: Equatable {
    enum Mode: Hashable { case manual, foreground, background }
    let login: UUID
    let mode: Mode
    static let interval: TimeInterval = 15 * 60

    func permits(login id: UUID, background: Bool) -> Bool {
        login == id && mode != .manual && (!background || mode == .background)
    }

    static func nextRefresh(prompt: Date?, backgroundEnabled: Bool, now: Date) -> Date? {
        guard backgroundEnabled else { return prompt }
        let next = now.addingTimeInterval(interval)
        return min(prompt ?? next, next)
    }
}

struct HostRunStamp: Equatable {
    let event: UUID
    let run: Int
    let phase: WorkerEvent.Phase
}

extension HostSnapshot {
    enum Change { case completed, failed }

    func change(from previous: HostSnapshot?) -> Change? {
        guard let previous, previous.login == login else { return nil }
        var success = false
        for (job, stamp) in latest where previous.latest[job] != stamp {
            if let old = previous.latest[job], stamp.run < old.run { continue }
            switch stamp.phase {
            case .failed, .interrupted: return .failed
            case .completed: success = true
            case .running: continue
            }
        }
        return success ? .completed : nil
    }
}
