import SwiftUI

struct ToolActivityDisclosure: View {
    @Environment(Workspace.self) private var workspace
    let steps: [ToolStep]
    @State private var expanded = false

    var body: some View {
        let routine = steps.filter(\.routine)
        VStack(alignment: .leading, spacing: 8) {
            let running = steps.filter { $0.state == .running }
            if let active = running.last {
                DisclosureGroup(isExpanded: $expanded) {
                    ForEach(steps.filter { $0.routine || $0.state == .running }) { ActionDetail(step: $0) }
                } label: {
                    HStack {
                        ProgressView().controlSize(.small)
                        Text(DisplayText.label(active.title)).lineLimit(2)
                        Spacer()
                        Text(active.started, style: .timer).monospacedDigit()
                    }.font(.subheadline)
                }
            } else if !routine.isEmpty {
                CompletedActions(steps: routine)
            }
            ForEach(steps.filter { !$0.routine && $0.state != .running }) { step in
                ActionDetail(step: step)
                if let review = workspace.pendingReviews.first(where: { $0.id == step.id })?.request {
                    Button("Review action") { workspace.presentation = .toolReview(review) }
                        .frame(minHeight: 44)
                }
            }
        }
        .tint(.primary)
    }
}

private extension ToolStep {
    var routine: Bool {
        state == .completed && !unconfirmed && !expiredApproval &&
            !(children ?? []).contains { $0.state != .completed }
    }
}

private struct CompletedActions: View {
    let steps: [ToolStep]

    private var summary: String {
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
        return String(localized: "\(steps.count) actions")
    }

    var body: some View {
        DisclosureGroup {
            ForEach(steps) { step in ActionDetail(step: step) }
        } label: {
            Label(DisplayText.label(summary), systemImage: "checkmark.circle")
                .font(.subheadline.weight(.medium))
        }
    }
}

private struct ActionDetail: View {
    let step: ToolStep

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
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
            if let file = step.filename {
                Text(verbatim: file).font(.caption.monospaced()).textSelection(.enabled)
            }
            DisclosureGroup("Details") {
                LabeledContent("Action ID", value: step.id.uuidString)
                    .font(.caption2.monospaced()).textSelection(.enabled)
                Text("\(DisplayText.label(step.permission.rawValue.capitalized)) · \(step.started, style: .time)")
            }
            .font(.caption).foregroundStyle(.secondary)
            if let children = step.children, !children.isEmpty {
                DisclosureGroup("Subtasks") {
                    ForEach(children) { child in
                VStack(alignment: .leading, spacing: 4) {
                    StepLine(title: child.title, state: child.state)
                    if let failure = child.failure {
                        Text(DisplayText.label(failure)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.leading, 16)
                    }
                }
            }
        }
        .padding(.vertical, 4)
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
