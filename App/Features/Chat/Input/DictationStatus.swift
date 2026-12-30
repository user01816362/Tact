import SwiftUI

struct DictationStatus: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Bindable var voice: InlineDictation
    @Binding var text: String
    let allowsAutomatic: Bool
    let conversation: UUID?
    @Environment(Workspace.self) private var workspace
    let send: () -> Void
    @State private var countdown = 0

    private var eligible: Bool {
        voice.host == nil && allowsAutomatic && voice.startedEmpty && phase == .active && voice.listening &&
            !text.hasPrefix("/") && !text.hasPrefix("@")
    }

    var body: some View {
        HStack {
            if voice.uploading {
                Text("Transcribing…")
            } else if voice.reviewing, let host = voice.host {
                Text("Upload audio to \(host)?").font(.subheadline)
            } else if voice.listening {
                HStack(spacing: 2) {
                    ForEach(voice.levels.indices, id: \.self) { index in
                        Capsule().frame(width: 3, height: 3 + 21 * voice.levels[index])
                    }
                }
                .frame(height: 26)
                .animation(reduceMotion ? nil : .linear(duration: 0.08), value: voice.levels)
                .accessibilityLabel("Listening…")
                if eligible && (countdown == 0 || !voice.automatic) {
                    Toggle("Auto-send · 4s", isOn: $voice.automatic)
                        .accessibilityLabel("Send after 4 seconds without changes")
                        .font(.caption)
                        .toggleStyle(.button)
                }
                if countdown > 0 && voice.automatic {
                    Button { voice.automatic = false } label: {
                        Label("Sending in \(countdown)…", systemImage: "pause.fill")
                            .font(.caption).monospacedDigit()
                            .frame(minHeight: 44)
                    }
                    .accessibilityHint("Cancel automatic sending")
                }
            } else {
                ProgressView("Preparing dictation…").controlSize(.small)
            }
            Spacer(minLength: 0)
            Button("Discard dictation", systemImage: "xmark") { voice.discard($text) }
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal)
        .onChange(of: eligible) { if !eligible { voice.automatic = false } }
        .task(id: eligible && voice.automatic ? voice.revision : nil) {
            countdown = 0
            let words = text
            guard eligible, voice.automatic, !words.isEmpty else { return }
            for seconds in (1...4).reversed() {
                countdown = seconds
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            guard !Task.isCancelled, voice.active, eligible, voice.automatic, text == words else { return }
            let resume = voice.handsFree
            if await voice.finishForSend(), phase == .active, text == words, allowsAutomatic {
                send()
                if resume, let conversation, workspace.running == conversation {
                    voice.awaitingReply = workspace.data.chats.first { $0.id == conversation }?.turns.last?.id
                }
            }
        }
    }
}
