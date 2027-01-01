import Foundation
import MetricKit
import Observation

@MainActor @Observable
final class PerformanceReports {
    static let shared = PerformanceReports()

    private let preference = "performance.enabled"
    private let history = "performance.samples"
    private(set) var enabled = false
    private(set) var samples: [PerformanceSample] = []
    @ObservationIgnored private var listener: Task<Void, Never>?

    private init() {
        guard UserDefaults.standard.bool(forKey: preference) else { return }
        if let data = UserDefaults.standard.data(forKey: history) {
            samples = (try? JSONDecoder().decode([PerformanceSample].self, from: data)) ?? []
        }
        setEnabled(true)
    }

    func setEnabled(_ newValue: Bool) {
        guard enabled != newValue else { return }
        enabled = newValue
        UserDefaults.standard.set(enabled, forKey: preference)
        guard enabled else {
            listener?.cancel()
            listener = nil
            samples = []
            UserDefaults.standard.removeObject(forKey: history)
            return
        }
        listener = Task {
            let manager = MetricManager()
            defer { withExtendedLifetime(manager) {} }
            for await report in manager.metricReports {
                guard !Task.isCancelled, enabled else { return }
                guard !report.intervalEntries.isEmpty else { continue }
                let updated = PerformanceSample(report: report).replacing(in: samples)
                guard updated != samples, let data = try? JSONEncoder().encode(updated) else { continue }
                samples = updated
                UserDefaults.standard.set(data, forKey: history)
            }
        }
    }
}

private extension PerformanceSample {
    init(report: MetricReport) {
        self.init(interval: report.timeRange, build: report.environment?.applicationBuildVersion,
                  multipleVersions: report.environment?.includesMultipleApplicationVersions == true)
        // Shorter intervals overlap the daily entry. Summing them would double-count work.
        for result in report.intervalEntries.fullDayEntry.values {
            switch result {
            case .totalForegroundTime(let metric): foregroundSeconds = metric.value.converted(to: .seconds).value
            case .cpuTime(let metric): cpuSeconds = metric.value.converted(to: .seconds).value
            case .gpuTime(let metric): gpuSeconds = metric.value.converted(to: .seconds).value
            case .peakMemory(let metric): peakBytes = metric.value.converted(to: .bytes).value
            case .logicalDiskWrites(let metric): writtenBytes = metric.value.converted(to: .bytes).value
            case .hangTime(let metric): hangs = metric.histogram.buckets.reduce(0) { $0 + $1.count }
            case .hitchTime(let metric):
                hitchSeconds = metric.totalHitchTime.converted(to: .seconds).value
                animationSeconds = metric.totalAnimationTime.converted(to: .seconds).value
            default: continue
            }
        }
    }
}
