import SwiftUI

struct MessageBar<Leading: View>: View {
    let prompt: LocalizedStringKey
    @Binding var text: String
    let conversationID: UUID?
    var valid = true
    var hasAttachments = false
    var allowsAutomatic = false
    var allowsParallel = false
    @Environment(Workspace.self) private var workspace
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var phase
    let voice: InlineDictation
    let send: () -> Void
    @ViewBuilder let leading: (@escaping () -> Void) -> Leading

    private func begin() {
        guard phase == .active, workspace.running == nil else { return }
        voice.begin(locale: locale, draft: $text, workspace: workspace)
    }

    var body: some View {
        if workspace.speech.playing != nil {
            Button("Stop speaking", systemImage: "stop.fill") { workspace.speech.stop() }
                .buttonStyle(.glass)
        }
        if voice.active {
            DictationStatus(voice: voice, text: $text, allowsAutomatic: allowsAutomatic, conversation: conversationID, send: send)
        }
        GlassEffectContainer(spacing: 4) {
            HStack(alignment: .bottom, spacing: 8) {
                leading(begin)
                    .disabled(voice.active)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .frame(width: 48, height: 48)
                TextField(prompt, text: $text, axis: .vertical)
                    .disabled(voice.active)
                    .foregroundStyle(.primary)
                    .lineLimit(1...6)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                RunAction(conversationID: conversationID, valid: valid, allowsParallel: allowsParallel,
                          hasContent: hasAttachments || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                          voice: voice, dictate: begin, send: send)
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
        .onDisappear { voice.stop() }
        .onChange(of: phase) { if phase == .background || (phase == .inactive && voice.listening) { voice.stop() } }
        .onChange(of: workspace.running) { if workspace.running != nil { voice.stop() } }
        .onChange(of: workspace.presentation != nil) { if workspace.presentation != nil { voice.stop() } }
    }
}

private struct RunAction: View {
    @Environment(Workspace.self) private var workspace
    let conversationID: UUID?
    let valid: Bool
    let allowsParallel: Bool
    let hasContent: Bool
    let voice: InlineDictation
    let dictate: () -> Void
    let send: () -> Void

    var body: some View {
        if voice.active {
            if voice.uploading {
                ProgressView()
            } else if voice.reviewing {
                Button("Upload", systemImage: "arrow.up.to.line", action: voice.upload)
                    .tactPrimaryAction()
            } else {
                Button("Stop recording", systemImage: "stop.fill", action: voice.finishRecording)
                    .tactPrimaryAction()
            }
        } else if let conversationID, let reply = workspace.parallelReplies[conversationID] {
            Button("Stop", systemImage: "stop.fill") { reply.cancel() }
                .buttonStyle(.glassProminent)
                .tint(.red)
        } else if let running = workspace.running {
            if running == conversationID {
                Button("Stop", systemImage: "stop.fill") {
                    guard workspace.running == conversationID else { return }
                    workspace.stop()
                }
                .buttonStyle(.glassProminent)
                .tint(.red)
            } else if allowsParallel && valid && hasContent {
                Button("Send now", systemImage: "arrow.up", action: send)
                    .tactPrimaryAction()
            } else {
                Button("View activity", systemImage: "clock") { workspace.presentation = .work }
                    .buttonStyle(.glass)
                    .accessibilityHint("Another conversation is running")
            }
        } else if !hasContent {
            Button("Dictate", systemImage: "mic", action: dictate)
                .buttonStyle(.glass)
                .disabled(!valid)
        } else if hasContent && valid {
            Button("Send", systemImage: "arrow.up", action: send)
                .tactPrimaryAction()
        } else {
            Button("Send", systemImage: "arrow.up", action: send)
                .buttonStyle(.glass)
                .disabled(true)
        }
    }
}
