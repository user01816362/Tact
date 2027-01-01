import SwiftUI

struct ReasoningProgress: View {
    let since: Date

    var body: some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Thinking")
            Text(since, style: .timer).monospacedDigit()
        }
        .font(.subheadline).foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

struct RetryStatus: View {
    let notice: RetryNotice

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(DisplayText.label(notice.reason), systemImage: "arrow.clockwise")
            Text("Retry \(notice.attempt) of \(RetryPolicy.maximumRetries) in \(notice.until, style: .timer)")
                .monospacedDigit()
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

struct TurnProgressView: View {
    @Environment(Workspace.self) private var workspace
    @State private var confirming = false
    let turn: Turn

    var body: some View {
        if turn.status == "Running" {
            let chat = workspace.data.chats.first { $0.turns.last?.id == turn.id }?.id
            let retry = chat.flatMap { $0 == workspace.running ? workspace.retry : workspace.parallelRetries[$0] }
            if let retry {
                RetryStatus(notice: retry)
            } else if let chat, let since = workspace.reasoningSince[chat] {
                ReasoningProgress(since: since)
            } else if let chat, let count = workspace.preparingTools[chat], count > 0 {
                ProgressView {
                    LabeledContent("Preparing tools", value: count.formatted())
                }
                .controlSize(.small)
            } else if turn.reply.isEmpty {
                ProgressView("Working").controlSize(.small)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(DisplayText.label(turn.failure ?? turn.status),
                      systemImage: turn.status == "Stopped" ? "stop.circle" : "exclamationmark.circle")
                    .font(.subheadline)
                if turn.steps?.contains(where: \.unconfirmed) == true {
                    Text("Check the destination before retrying. The action may have completed.")
                        .font(.footnote)
                } else if let recovery = turn.recovery {
                    let retry = recovery.exchanges.isEmpty && recovery.proposal == nil
                    HStack {
                        Button(retry ? String(localized: "Retry") : String(localized: "Resume"), systemImage: retry ? "arrow.clockwise" : "play.fill") { confirming = true }
                            .buttonStyle(.bordered)
                            .disabled(workspace.running != nil)
                            .confirmationDialog(retry ? String(localized: "Retry this request?") : String(localized: "Resume this answer?"), isPresented: $confirming, titleVisibility: .visible) {
                                Button(retry ? String(localized: "Retry") : String(localized: "Resume")) { workspace.resume(turn.id) }
                            } message: {
                                if recovery.proposal != nil {
                                    Text("Review the saved request again before any action runs.")
                                } else if retry {
                                    Text("This replaces the partial reply and sends the conversation to the same model again. The provider may charge for another request.")
                                } else {
                                    Text("This replaces the unfinished part of the reply and sends the saved conversation and tool results to the same model. The provider may charge for another request.")
                                }
                            }
                        Button("Discard", role: .destructive) {
                            workspace.discardRecovery(turn.id)
                        }
                        .buttonStyle(.borderless)
                        .disabled(workspace.running != nil)
                    }
                    .font(.subheadline)
                }
            }
        }
    }
}
