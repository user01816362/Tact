import SwiftUI

struct DictationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    let canAutoSend: Bool
    let insert: (String, Bool) -> Void
    @State private var automatic = false
    @State private var pending: String?
    @State private var countdown = 0
    @State private var visible = false
    @State private var capture: Task<Void, Never>?
    @State private var listening = false
    @State private var text = ""
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let failure {
                    ContentUnavailableView {
                        Label("Dictation unavailable", systemImage: "mic.slash")
                    } description: { Text(failure) }
                } else if !listening && capture != nil {
                    ProgressView("Preparing dictation…")
                } else {
                    ScrollView {
                        Text(verbatim: text)
                            .font(.title3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .defaultScrollAnchor(.bottom)
                    if capture != nil {
                        if canAutoSend {
                            Toggle("Send after 4 seconds without changes", isOn: $automatic)
                            if countdown > 0 && automatic {
                                Text("Sending in \(countdown)…").monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                        Button("Stop recording", systemImage: "stop.fill") { cancelRecording() }
                            .buttonStyle(.glassProminent)
                            .tint(.red)
                    } else {
                        Button("Dictate again", systemImage: "mic") { begin() }.buttonStyle(.glass)
                    }
                }
            }
            .padding()
            .navigationTitle(listening && capture != nil ? String(localized: "Listening…") : String(localized: "Dictate"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { cancelRecording(); dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Insert") {
                        insert(text.trimmingCharacters(in: .whitespacesAndNewlines), false)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || capture != nil)
                }
            }
        }
        .onAppear { visible = true; begin() }
        .onDisappear { visible = false; cancelRecording() }
        .onChange(of: phase) {
            if phase != .active { automatic = false; pending = nil }
            if phase == .background { cancelRecording() }
        }
        .task(id: automatic && canAutoSend && capture != nil ? text : "") {
            countdown = 0
            let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard automatic, canAutoSend, capture != nil, !words.isEmpty else { return }
            for seconds in (1...4).reversed() {
                countdown = seconds
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            guard !Task.isCancelled, visible, phase == .active, automatic, canAutoSend else { return }
            pending = words
            capture?.cancel()
        }
    }

    private func cancelRecording() {
        pending = nil
        automatic = false
        capture?.cancel()
    }

    private func begin() {
        guard capture == nil else { return }
        listening = false
        text = ""
        capture = Task {
            defer {
                capture = nil
                // Final speech recognition can revise words after Stop. Keep those edits for review.
                if let pending, visible, phase == .active, automatic, canAutoSend,
                   pending == text.trimmingCharacters(in: .whitespacesAndNewlines) {
                    insert(pending, true)
                    dismiss()
                }
                pending = nil
                automatic = false
            }
            do {
                try await LiveDictation.listen(locale: locale) { transcript in
                    listening = true
                    text = transcript
                }
            } catch {
                if !Task.isCancelled && text.isEmpty { failure = error.localizedDescription }
            }
        }
    }
}
