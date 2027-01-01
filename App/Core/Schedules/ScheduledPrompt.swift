import Foundation

struct ScheduledPrompt: Identifiable, Codable {
    var id = UUID()
    let owner: UUID
    let bot: Bool
    let instructions: String
    let endpoint: String
    let model: String
    let prompt: String
    var date: Date
    enum Frequency: String, Codable { case once, hourly, daily, weekly }
    var frequency: Frequency?
    var skillVersion: UUID?
    var workspaceReads: Bool?
    var paused: Bool?

    func next(after now: Date, calendar: Calendar = .current) -> Self? {
        guard let frequency, frequency != .once else { return nil }
        if frequency == .hourly {
            var copy = self
            copy.id = UUID()
            let elapsed = max(0, now.timeIntervalSince(date))
            copy.date = date.addingTimeInterval(((elapsed / 3600).rounded(.down) + 1) * 3600)
            return copy
        }
        var components = calendar.dateComponents([.hour, .minute, .second], from: date)
        if frequency == .weekly { components.weekday = calendar.component(.weekday, from: date) }
        guard let nextDate = calendar.nextDate(after: max(date, now), matching: components,
                                               matchingPolicy: .nextTimePreservingSmallerComponents) else { return nil }
        var copy = self
        copy.id = UUID()
        copy.date = nextDate
        return copy
    }
    var blocked = false
    var background: Bool?
    var window: TimeInterval { background == true ? 3600 : 300 }

    var enabled: Bool { !blocked && paused != true }
    var repeating: Bool { frequency != nil && frequency != .once }

    func expired(at now: Date) -> Bool {
        now.timeIntervalSince(date) >= window
    }

    func eligible(at now: Date) -> Bool {
        enabled && date <= now && !expired(at: now)
    }

    func pending(at now: Date) -> Bool {
        enabled && (repeating || !expired(at: now))
    }

    // Preserve a repeat still in its delivery window when waking after a long absence.
    func occurrence(at now: Date) -> Self? {
        guard enabled else { return nil }
        return expired(at: now) ? next(after: now.addingTimeInterval(-window)) : self
    }
}
