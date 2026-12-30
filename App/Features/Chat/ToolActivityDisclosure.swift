import SwiftUI

struct ToolActivityDisclosure: View {
    @Environment(Workspace.self) private var workspace
    let steps: [ToolStep]

    private var summary: String {
        if let step = steps.last, step.state.active {
            return step.state == .waiting ? "Waiting for approval" : step.title
        }
        if steps.count == 1, let step = steps.first, step.state == .completed {
            let file = step.filename ?? String(localized: "File")
            switch step.operation {
            case "read_file": return String(localized: "Read \(file)")
            case "write_file": return step.isMemory ? "Memory updated" : String(localized: "Saved \(file)")
            case "recall": return "Read memory"
            case "list_files": return "Listed files"
            case "remember": return "Memory updated"
            case "check_swift_syntax": return "Checked Swift syntax"
            default: break
            }
        }
        let issues = steps.count { $0.state != .completed }
        let actions = String(localized: "\(steps.count) actions")
        return issues == 0 ? actions : String(localized: "\(actions) · \(issues) incomplete")
    }

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(steps) { step in
                    VStack(alignment: .leading, spacing: 6) {
                        StepLine(title: DisplayText.label(step.title), state: step.state)
                        if let url = step.workflowURL {
                            Link("Open on GitHub", destination: url)
                        }
                        if step.unconfirmed {
                            Label("Check the destination before retrying. The action may have completed.", systemImage: "exclamationmark.triangle")
                                .font(.footnote)
                        } else if step.expiredApproval {
                            Text("Approval expired").font(.footnote)
                        }
                        LabeledContent("Action ID", value: step.id.uuidString)
                            .font(.caption2.monospaced()).textSelection(.enabled)
                        if let file = step.filename {
                            Text(verbatim: file).font(.caption.monospaced()).textSelection(.enabled)
                        }
                        Text("\(DisplayText.label(step.permission.rawValue.capitalized)) · \(step.started, style: .time)")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(step.children ?? []) { child in
                            VStack(alignment: .leading, spacing: 4) {
                                StepLine(title: child.title, state: child.state)
                                if let failure = child.failure {
                                    Text(DisplayText.label(failure)).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.leading, 16)
                        }
                        if let review = workspace.pendingReviews.first(where: { $0.id == step.id })?.request {
                            Button("Review action") { workspace.presentation = .toolReview(review) }
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        } label: {
            Label(DisplayText.label(summary), systemImage: "wrench.and.screwdriver")
                .font(.subheadline.weight(.medium)).foregroundStyle(.primary)
        }
        .tint(.primary)
    }
}

private struct StepLine: View {
    let title: String
    let state: ToolStep.State

    private var symbol: String {
        switch state {
        case .running: "clock"
        case .waiting: "hand.raised"
        case .completed: "checkmark.circle"
        case .failed: "exclamationmark.circle"
        case .declined, .interrupted, .stopped: "minus.circle"
        }
    }

    var body: some View {
        LabeledContent {
            Text(DisplayText.label(state.rawValue.capitalized)).foregroundStyle(.secondary)
        } label: {
            Label(title, systemImage: symbol)
        }
        .font(.subheadline)
    }
}
