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

@main struct TactWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TactActivity", provider: TimelineSource()) { entry in
            VStack(alignment: .leading, spacing: 6) {
                Button(intent: OpenActivityIntent()) {
                    Label("Tact", systemImage: "clock").font(.headline)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open activity")
                if let summary = entry.summary {
                    if summary.waiting { Text("Approval needed") }
                    else if summary.active { Text("Running") }
                    else { Text("Idle") }
                    Text("\(summary.chats) chats").font(.caption)
                    Text("\(summary.groups) groups").font(.caption)
                    Text(summary.updated, style: .time).font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("Open Tact to view activity.").font(.caption)
                }
            }.containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Activity")
        .description("Last recorded activity for the selected profile.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
