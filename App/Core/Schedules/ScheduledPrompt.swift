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
    enum Frequency: String, Codable { case once, daily, weekly }
    var frequency: Frequency?

    func next(after now: Date, calendar: Calendar = .current) -> Self? {
        guard let frequency, frequency != .once else { return nil }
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

    func eligible(at now: Date) -> Bool {
        !blocked && date <= now && now.timeIntervalSince(date) < window
    }
}
