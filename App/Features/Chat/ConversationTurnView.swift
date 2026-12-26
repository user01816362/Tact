import SwiftUI

struct ConversationTurnView: View {
    let turn: Turn
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PromptMessageView(prompt: turn.prompt, onEdit: onEdit, onRetry: onRetry, canRetry: canRetry)

            TurnResponse(turn: turn)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TurnResponse: View {
    let turn: Turn

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let events = turn.events, !events.isEmpty {
                ToolActivityDisclosure(events: events)
            }

            if !turn.reply.isEmpty {
                ReplyView(text: turn.reply)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if turn.status != "Completed" {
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

private struct ToolActivityDisclosure: View {
    let events: [String]

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                Text(verbatim: events.map { "• " + $0 }.joined(separator: "\n"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(.top, 8)
        } label: {
            Label("Tool activity · \(events.count)", systemImage: "wrench.and.screwdriver")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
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
