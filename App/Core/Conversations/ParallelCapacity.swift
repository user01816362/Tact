import Foundation

struct ParallelCapacity {
    static let range = 0...6
    static let standard = 2
    let limit: Int
    let running: Int

    init(preference: Int?, running: Int) {
        limit = preference.flatMap { Self.range.contains($0) ? $0 : nil } ?? Self.standard
        self.running = running
    }

    var available: Bool { running < limit }
}
