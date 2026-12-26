import SwiftUI

struct MessageField: View {
    let prompt: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        TextField(prompt, text: $text, axis: .vertical)
            .lineLimit(1...6)
            .textFieldStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }
}

struct RunAction: View {
    @Environment(Workspace.self) private var workspace
    let conversationID: UUID?
    let canSend: Bool
    let send: () -> Void

    var body: some View {
        if let running = workspace.running {
            if running == conversationID {
                Button("Stop", systemImage: "stop.fill") {
                    guard workspace.running == conversationID else { return }
                    workspace.stop()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            } else {
                Button("View activity", systemImage: "clock") { workspace.tab = .activity }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .accessibilityHint("Another conversation is running")
            }
        } else {
            Button("Send", systemImage: "arrow.up", action: send)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                .disabled(!canSend)
        }
    }
}
