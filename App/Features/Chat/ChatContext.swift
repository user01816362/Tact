import SwiftUI

struct ChatContext: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let agentID: UUID
    let conversationID: UUID?

    var body: some View {
        let provider = workspace.data.provider(for: agentID)
        let chat = workspace.data.chats.first { $0.id == conversationID }
        Form {
            Section {
                ContextDisplayPicker()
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
                    Toggle("Compact automatically", isOn: Binding(
                        get: { chat.autoCompact == true },
                        set: { workspace.setCompaction(chat.id, automatic: $0) }
                    ))
                    .disabled(provider.contextLimit == nil && chat.autoCompact != true)
                    Button("Compact now") { workspace.compact(chat.id); dismiss() }
                        .disabled(chat.compactThrough == nil)
                    if let summary = chat.summary {
                        DisclosureGroup("Summary") { Text(verbatim: summary.text).textSelection(.enabled) }
                        Button("Use full history") { workspace.setCompaction(chat.id, reset: true) }
                            .disabled(chat.turns.last?.recovery != nil)
                    }
                } footer: {
                    Text("Automatic compaction runs at 80% of a known window when usage is reported. Each summary uses an extra model request. The latest exchange and the full transcript stay on this device.")
                }
                .disabled(workspace.running != nil)
                Section("Reported tokens") { TokenRows(usage: chat.reportedUsage) }
            }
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
