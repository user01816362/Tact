import SwiftUI

struct MessageBar<Leading: View>: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    let conversationID: UUID?
    var valid = true
    var hasAttachments = false
    var dictate: (() -> Void)? = nil
    let send: () -> Void
    @ViewBuilder let leading: () -> Leading

    var body: some View {
        GlassEffectContainer(spacing: 4) {
            HStack(alignment: .bottom, spacing: 8) {
                leading()
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .frame(width: 48, height: 48)
                TextField(prompt, text: $text, axis: .vertical)
                    .lineLimit(1...6)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                RunAction(conversationID: conversationID, valid: valid,
                          hasContent: hasAttachments || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          dictate: dictate, send: send)
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .frame(width: 48, height: 48)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .tactContentWidth(880)
    }
}

private struct RunAction: View {
    @Environment(Workspace.self) private var workspace
    let conversationID: UUID?
    let valid: Bool
    let hasContent: Bool
    let dictate: (() -> Void)?
    let send: () -> Void

    var body: some View {
        if let running = workspace.running {
            if running == conversationID {
                Button("Stop", systemImage: "stop.fill") {
                    guard workspace.running == conversationID else { return }
                    workspace.stop()
                }
                .buttonStyle(.glassProminent)
                .tint(.red)
            } else {
                Button("View activity", systemImage: "clock") { workspace.tab = .activity }
                    .buttonStyle(.glass)
                    .accessibilityHint("Another conversation is running")
            }
        } else if !hasContent, let dictate {
            Button("Dictate", systemImage: "mic", action: dictate)
                .buttonStyle(.glass)
                .disabled(!valid)
        } else if hasContent && valid {
            Button("Send", systemImage: "arrow.up", action: send)
                .buttonStyle(.glassProminent)
        } else {
            Button("Send", systemImage: "arrow.up", action: send)
                .buttonStyle(.glass)
                .disabled(true)
        }
    }
}
