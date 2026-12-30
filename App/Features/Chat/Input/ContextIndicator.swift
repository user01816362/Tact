import SwiftUI

struct ContextDisplayPicker: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        Picker("Context display", selection: Binding(
            get: { workspace.data.contextDisplay ?? .gauge },
            set: { value in
                let previous = workspace.data.contextDisplay
                workspace.data.contextDisplay = value
                if !workspace.save() { workspace.data.contextDisplay = previous }
            }
        )) {
            Text("Gauge").tag(ContextDisplay.gauge)
            Text("Percentage").tag(ContextDisplay.percentage)
            Text("Tokens").tag(ContextDisplay.tokens)
        }
    }
}

struct ContextIndicator: View {
    @Environment(Workspace.self) private var workspace
    let count: Int?
    let limit: Int?
    let compacting: Bool
    let show: () -> Void

    private var ratio: Double? {
        guard let count, let limit, limit > 0 else { return nil }
        return Double(count) / Double(limit)
    }

    private var usage: String {
        guard let count else { return String(localized: "No usage reported") }
        let tokens = String(localized: "Last request") + " " + count.formatted()
        guard let ratio else { return tokens }
        return tokens + ", " + ratio.formatted(.percent.precision(.fractionLength(0)))
    }

    var body: some View {
        Button(action: show) {
            Group {
                if compacting {
                    ProgressView()
                } else if let count {
                    switch (workspace.data.contextDisplay ?? .gauge, ratio) {
                    case (.gauge, let ratio?):
                        Gauge(value: min(1, max(0, ratio))) { Text("Context window") }
                            .gaugeStyle(.accessoryCircularCapacity)
                    case (.percentage, let ratio?):
                        Text(ratio.formatted(.percent.precision(.fractionLength(0))))
                    case (.tokens, _):
                        Text(count, format: .number.notation(.compactName))
                    default:
                        Image(systemName: "chart.pie")
                    }
                } else {
                    Image(systemName: "chart.pie")
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Context and usage")
        .accessibilityValue(compacting ? String(localized: "Compacting") : usage)
        .contextMenu { ContextDisplayPicker().pickerStyle(.inline) }
    }
}
