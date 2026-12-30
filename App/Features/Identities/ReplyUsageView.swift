import SwiftUI

struct ReplyUsageView: View {
    @Environment(Workspace.self) private var workspace
    var owner: Identity? = nil
    @State private var limits = false
    @State private var days = 7

    private var since: Date? {
        let calendar = Calendar.current
        return days == 0 ? nil : calendar.date(byAdding: .day, value: 1 - days, to: calendar.startOfDay(for: Date()))
    }

    var body: some View {
        List {
            if owner == nil {
                Picker("Reply usage", selection: $limits) {
                    Text("Tokens").tag(false)
                    Text("Limits").tag(true)
                }.pickerStyle(.segmented)
            }
            if limits {
                UsageLimits()
            } else {
                tokens
            }
        }
        .navigationTitle("Reply usage")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var tokens: some View {
        let report = ReplyUsage(workspace.data, owner: owner?.id, since: since)
        Section {
            Picker("Period", selection: $days) {
                Text("7 days").tag(7)
                Text("30 days").tag(30)
                Text("All").tag(0)
            }.pickerStyle(.segmented)
        }
        Group {
            if report.routes.isEmpty {
                Text("No completed replies in this period.").foregroundStyle(.secondary)
            } else {
                Section {
                    ForEach(report.routes.sorted { $0.value.tokens > $1.value.tokens }, id: \.key) { row in
                        let provider = workspace.data.connections.first { $0.endpoint == row.key.endpoint }
                        let host = row.key.endpoint.flatMap { URL(string: $0)?.host }
                        VStack(alignment: .leading) {
                            Text(verbatim: row.key.model ?? String(localized: "Unknown"))
                            Text(verbatim: provider?.displayName ?? host ?? String(localized: "Unknown"))
                                .font(.caption).foregroundStyle(.secondary)
                            counts(row.value)
                        }
                    }
                } header: {
                    Text("By model")
                } footer: {
                    Text("Completed replies in saved chats and groups. Token totals include reported calls only. Copies and separate compaction requests are excluded.")
                }
                Section("Daily activity") {
                    ForEach(report.daily.keys.sorted(by: >), id: \.self) { day in
                        if let value = report.daily[day] {
                            VStack(alignment: .leading) {
                                Text(day, style: .date)
                                counts(value)
                            }
                        }
                    }
                }
            }
        }
    }

    private func counts(_ value: ReplyUsage.Counts) -> some View {
        VStack {
            LabeledContent("Replies", value: value.replies.formatted())
            LabeledContent("Reported tokens", value: value.missing == value.replies
                           ? String(localized: "Unknown") : value.tokens.formatted())
            if value.missing > 0 {
                LabeledContent("Without token reports", value: value.missing.formatted())
            }
        }.font(.subheadline).monospacedDigit()
    }
}
