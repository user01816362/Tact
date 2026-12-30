import SwiftUI

struct ReplyFooter: View {
    let turn: Turn
    let details: () -> Void
    let onEdit: () -> Void
    let onRetry: () -> Void
    let canRetry: Bool

    var body: some View {
        HStack(spacing: 4) {
            Button(action: details) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        if let duration = turn.duration {
                            Label(Duration.seconds(duration).formatted(.units(allowed: [.hours, .minutes, .seconds])),
                                  systemImage: "clock")
                        }
                        if let usage = turn.usage {
                            HStack(spacing: 4) {
                                Text(usage.total, format: .number.notation(.compactName))
                                Text("Tokens")
                            }
                        }
                        if turn.duration == nil && turn.usage == nil { Text("Message details") }
                    }.fixedSize()
                    Image(systemName: "info.circle")
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .font(.caption.monospacedDigit())
            .accessibilityHint("Message details")
            Spacer(minLength: 0)
            if !turn.reply.isEmpty {
                CopyTextButton(value: turn.reply, title: "Copy response")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
            Menu {
                ReadReplyButton(id: turn.id, text: turn.reply)
                Button("Message details", systemImage: "info.circle", action: details)
                Button("Edit in new chat", systemImage: "pencil", action: onEdit)
                Button("Try again in new chat", systemImage: "arrow.clockwise", action: onRetry)
                    .disabled(!canRetry)
            } label: {
                Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
            }
            .accessibilityLabel("More")
        }
        .foregroundStyle(.secondary)
        .buttonStyle(.plain)
    }
}
