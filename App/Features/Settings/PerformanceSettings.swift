import SwiftUI

struct PerformanceSettings: View {
    private let reports = PerformanceReports.shared

    var body: some View {
        Form {
            Section {
                Toggle("Keep daily reports", isOn: Binding(
                    get: { reports.enabled },
                    set: { reports.setEnabled($0) }
                ))
            } footer: {
                Text("Tact keeps up to seven reports locally across all profiles. Turning this off clears the history.")
            }
            if reports.enabled {
                if reports.samples.isEmpty {
                    Text("Waiting for iOS to deliver the first daily report.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(reports.samples) { sample in
                        DisclosureGroup {
                            PerformanceDetails(sample: sample)
                        } label: {
                            Text(sample.interval.start, format: .dateTime.year().month().day())
                        }
                    }
                }
            }
        }
        .navigationTitle("Performance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PerformanceDetails: View {
    let sample: PerformanceSample

    var body: some View {
        LabeledContent("Report period", value: (sample.interval.start..<sample.interval.end).formatted(date: .abbreviated, time: .shortened))
        if sample.multipleVersions {
            Text("Includes multiple app versions")
        } else if let build = sample.build {
            LabeledContent("Build", value: build)
        }
        seconds("Foreground time", sample.foregroundSeconds)
        seconds("CPU time", sample.cpuSeconds)
        seconds("GPU time", sample.gpuSeconds)
        bytes("Peak memory", sample.peakBytes)
        bytes("Logical disk writes", sample.writtenBytes)
        if let count = sample.hangs {
            LabeledContent("App hangs", value: count.formatted())
        }
        if let ratio = sample.hitchMillisecondsPerSecond {
            LabeledContent("Hitch time per second of animation", value:
                Measurement(value: ratio, unit: UnitDuration.milliseconds)
                    .formatted(.measurement(width: .abbreviated, usage: .asProvided)))
        }
    }

    @ViewBuilder
    private func seconds(_ label: LocalizedStringKey, _ value: Double?) -> some View {
        if let value {
            LabeledContent(label, value: Measurement(value: value, unit: UnitDuration.seconds)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided)))
        }
    }

    @ViewBuilder
    private func bytes(_ label: LocalizedStringKey, _ value: Double?) -> some View {
        if let value, let count = Int64(exactly: value.rounded()) {
            LabeledContent(label, value: count.formatted(.byteCount(style: .memory)))
        }
    }
}
