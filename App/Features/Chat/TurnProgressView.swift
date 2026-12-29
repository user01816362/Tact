import SwiftUI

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
            if workspace.parallelReplies.keys.contains(where: { id in
                workspace.data.chats.first(where: { $0.id == id })?.turns.last?.id == turn.id
            }) {
                ProgressView("Working").controlSize(.small)
            } else if let retry = workspace.retry {
                RetryStatus(notice: retry)
            } else if workspace.preparingTools > 0 {
                ProgressView {
                    LabeledContent("Preparing tools", value: workspace.preparingTools.formatted())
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
                    let retry = recovery.exchanges.isEmpty
                    HStack {
                        Button(retry ? String(localized: "Retry") : String(localized: "Resume"), systemImage: retry ? "arrow.clockwise" : "play.fill") { confirming = true }
                            .buttonStyle(.bordered)
                            .disabled(workspace.running != nil)
                            .confirmationDialog(retry ? String(localized: "Retry this request?") : String(localized: "Resume this answer?"), isPresented: $confirming, titleVisibility: .visible) {
                                Button(retry ? String(localized: "Retry") : String(localized: "Resume")) { workspace.resume(turn.id) }
                            } message: {
                                if retry {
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
