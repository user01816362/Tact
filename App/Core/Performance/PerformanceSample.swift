import Foundation

struct PerformanceSample: Codable, Identifiable, Equatable, Sendable {
    let interval: DateInterval
    let build: String?
    let multipleVersions: Bool
    var foregroundSeconds: Double?
    var cpuSeconds: Double?
    var gpuSeconds: Double?
    var peakBytes: Double?
    var writtenBytes: Double?
    var hangs: Int?
    var hitchSeconds: Double?
    var animationSeconds: Double?

    var id: Date { interval.end }

    var hitchMillisecondsPerSecond: Double? {
        guard let hitchSeconds, let animationSeconds, animationSeconds > 0 else { return nil }
        return hitchSeconds * 1_000 / animationSeconds
    }

    func replacing(in history: [Self]) -> [Self] {
        let others = history.filter { $0.id != id }
        return Array(([self] + others).sorted { $0.id > $1.id }.prefix(7))
    }
}
