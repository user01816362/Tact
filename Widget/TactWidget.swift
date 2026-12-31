import AppIntents
import WidgetKit
import SwiftUI

private struct Entry: TimelineEntry {
    var date = Date()
    var summary: RunSummary?
}

private struct TimelineSource: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry() }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(read())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [read()], policy: .after(Date.now.addingTimeInterval(1800))))
    }

    private func read() -> Entry {
        guard let url = RunSummary.url, let data = try? Data(contentsOf: url) else { return Entry() }
        return Entry(summary: try? JSONDecoder().decode(RunSummary.self, from: data))
    }
}

struct TactWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TactActivity", provider: TimelineSource()) { entry in
            ActivityWidgetBody(summary: entry.summary)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Activity")
        .description("Activity counts from your last update. Choose profiles in Tact’s notification settings.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct ActivityWidgetBody: View {
    @Environment(\.widgetFamily) private var family
    let summary: RunSummary?

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Button(intent: OpenActivityIntent()) {
                    if summary?.allProfiles == true {
                        Label("All profiles", systemImage: "person.2").font(.headline)
                    } else {
                        Label("Tact", systemImage: "clock").font(.headline)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open activity")
                if let summary {
                    if summary.waiting {
                        Button(intent: OpenReviewIntent()) { Text("Approval needed") }
                            .buttonStyle(.plain)
                    }
                    else if summary.active { Text("Running") }
                    else { Text("Idle") }
                    if family != .accessoryRectangular {
                        Text("\(summary.chats) chats").font(.caption)
                        Text("\(summary.groups) groups").font(.caption)
                    }
                    Text(summary.updated, style: .relative).font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("Open Tact to view activity.").font(.caption)
                }
            }
            if family == .systemMedium, let summary {
                Divider()
                VStack(alignment: .leading, spacing: 3) {
                    row("Tasks", summary.tasks)
                    row("Approvals", summary.approvals)
                    row("Queued", summary.queued)
                    row("Scheduled", summary.scheduled)
                    row("Group inbox", summary.inbox)
                    row("Terminals", summary.terminals)
                }
                .font(.caption)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .privacySensitive()
    }

    private func row(_ label: LocalizedStringKey, _ count: Int?) -> some View {
        LabeledContent(label, value: count?.formatted() ?? "–")
            .monospacedDigit()
    }
}
