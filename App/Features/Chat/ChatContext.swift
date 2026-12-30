import SwiftUI

struct ChatContext: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var refreshFailed = false
    let agentID: UUID
    let conversationID: UUID?

    var body: some View {
        let provider = workspace.data.provider(for: agentID)
        let chat = workspace.data.chats.first { $0.id == conversationID }
        Form {
            Section {
                ContextDisplayPicker()
                if refreshFailed {
                    Text("Couldn’t refresh model details. Showing saved information.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                LabeledContent("Model", value: provider.model.isEmpty ? String(localized: "None") : provider.model)
                LabeledContent("Context window", value: provider.contextLimit?.formatted() ?? String(localized: "Unknown"))
                if let count = chat?.lastContext(for: provider) {
                    LabeledContent("Last request", value: count.formatted())
                    if let limit = provider.contextLimit {
                        LabeledContent("Unused in last request", value: max(0, limit - count).formatted())
                        ProgressView(value: min(1, Double(count) / Double(limit)))
                            .accessibilityLabel("Context window")
                    }
                }
            } footer: {
                Text("Last request includes input and output. The next request may use a different amount.")
            }
            if let chat {
                Section {
                    CompactionControls(chat: chat, limit: provider.contextLimit)
                    Button("Compact now") { workspace.compact(chat.id); dismiss() }
                        .disabled(chat.compactThrough == nil)
                    if let summary = chat.summary {
                        DisclosureGroup("Summary") { Text(verbatim: summary.text).textSelection(.enabled) }
                        Button("Use full history") { workspace.setCompaction(chat.id, reset: true) }
                            .disabled(chat.turns.last?.recovery != nil)
                    }
                } footer: {
                    Text("Automatic compaction uses the last reported request size. Each summary uses an extra model request. The latest exchange and the full transcript stay on this device.")
                }
                .disabled(workspace.running != nil || workspace.parallelReplies[chat.id] != nil)
                if let records = chat.compactions, !records.isEmpty {
                    DisclosureGroup("Compaction history") {
                        ForEach(records.reversed()) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: record.model)
                                Text(record.date, format: .dateTime).foregroundStyle(.secondary)
                                if let count = record.lastRequest { LabeledContent("Last request", value: count.formatted()) }
                                if let output = record.summaryTokens { LabeledContent("Summary tokens", value: output.formatted()) }
                            }.font(.subheadline)
                        }
                    }
                }
                if chat.lastContext(for: provider) != nil {
                    Section("Last request") { TokenRows(usage: chat.turns.last?.lastRequest) }
                }
                Section("Reported tokens") { TokenRows(usage: chat.reportedUsage) }
            }
        }
        .task(id: agentID) {
            do { try await workspace.refreshModel(for: agentID) }
            catch { if !Task.isCancelled { refreshFailed = true } }
        }
        .navigationTitle("Context and usage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }
}

struct TokenRows: View {
    let usage: TokenUsage?

    var body: some View {
        if let usage {
            LabeledContent("Input tokens", value: usage.input.formatted())
            LabeledContent("Output tokens", value: usage.output.formatted())
            if let cached = usage.cached { LabeledContent("Cached input", value: cached.formatted()) }
            if let reasoning = usage.reasoning { LabeledContent("Reasoning tokens", value: reasoning.formatted()) }
            LabeledContent("Total tokens", value: usage.total.formatted())
        } else {
            Text("No usage reported").foregroundStyle(.secondary)
        }
    }
}

struct TurnDetails: View {
    @Environment(\.dismiss) private var dismiss
    let turn: Turn

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Model", value: turn.model)
                    if let effort = turn.effort { LabeledContent("Reasoning effort", value: DisplayText.label(effort.capitalized)) }
                    if let limit = turn.contextLimit { LabeledContent("Context window", value: limit.formatted()) }
                    if let duration = turn.duration {
                        LabeledContent("Elapsed", value: Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes, .seconds])))
                    }
                    if let requests = turn.requests { LabeledContent("Completed requests", value: requests.formatted()) }
                }
                Section {
                    TokenRows(usage: turn.usage)
                } header: {
                    Text("Reported tokens")
                } footer: {
                    Text("Only reported requests are counted. Cached and reasoning tokens are already included.")
                }
                Section {
                    LabeledContent("Message", value: turn.id.uuidString)
                    LabeledContent("Date", value: turn.date.formatted())
                    if let endpoint = turn.endpoint { LabeledContent("Endpoint", value: endpoint) }
                }
                .textSelection(.enabled)
            }
            .navigationTitle("Message details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
