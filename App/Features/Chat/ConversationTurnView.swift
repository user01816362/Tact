import SwiftUI

struct ConversationTurnView: View {
    let agent: Agent
    let turn: Turn
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PromptMessageView(prompt: turn.prompt, onEdit: onEdit, onRetry: onRetry, canRetry: canRetry)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    AgentMark(agent: agent, size: 28)
                    Text(agent.name).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 4)
                    if turn.status != "Running", !turn.reply.isEmpty {
                        CopyTextButton(value: turn.reply, title: "Copy response")
                            .labelStyle(.iconOnly).foregroundStyle(.secondary)
                    }
                }
                TurnResponse(turn: turn)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TurnResponse: View {
    let turn: Turn

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let steps = turn.steps, !steps.isEmpty {
                ToolActivityDisclosure(steps: steps)
            } else if let events = turn.events, !events.isEmpty {
                DisclosureGroup("Tool activity") {
                    Text(verbatim: events.joined(separator: "\n")).font(.subheadline).textSelection(.enabled)
                }
            }

            if !turn.reply.isEmpty {
                ReplyView(text: turn.reply)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if turn.status != "Completed" && turn.steps?.last?.state.active != true {
                TurnProgressView(status: turn.status)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PromptMessageView: View {
    let prompt: String
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        HStack(alignment: .bottom) {
            Spacer(minLength: 24)
            Text(prompt)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
                .contextMenu {
                    Button("Copy message", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = prompt
                    }
                    Button("Edit in new chat", systemImage: "pencil", action: onEdit)
                    Button("Try again in new chat", systemImage: "arrow.clockwise", action: onRetry)
                        .disabled(!canRetry)
                }
        }
        .frame(maxWidth: .infinity)
    }
}

private struct TurnProgressView: View {
    let status: String

    var body: some View {
        HStack(spacing: 9) {
            if status == "Running" {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: status == "Completed" ? "checkmark.circle" : "exclamationmark.circle")
                    .foregroundStyle(status == "Failed" ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            }
            Text(status)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}
