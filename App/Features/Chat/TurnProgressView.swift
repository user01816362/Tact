import SwiftUI

struct RetryStatus: View {
    let notice: RetryNotice

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(notice.reason, systemImage: "arrow.clockwise")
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
            if let retry = workspace.retry {
                RetryStatus(notice: retry)
            } else if turn.reply.isEmpty {
                ProgressView("Working").controlSize(.small)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(turn.failure ?? turn.status,
                      systemImage: turn.status == "Stopped" ? "stop.circle" : "exclamationmark.circle")
                    .font(.subheadline)
                if turn.recovery != nil {
                    HStack {
                        Button("Resume", systemImage: "play.fill") { confirming = true }
                            .buttonStyle(.bordered)
                            .disabled(workspace.running != nil)
                            .confirmationDialog("Resume this answer?", isPresented: $confirming, titleVisibility: .visible) {
                                Button("Resume") { workspace.resume(turn) }
                            } message: {
                                Text("This replaces the unfinished part of the reply and sends the saved conversation and tool results to the same model. The provider may charge for another request.")
                            }
                        Button("Discard saved progress", role: .destructive) {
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
