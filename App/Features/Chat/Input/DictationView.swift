import SwiftUI

struct DictationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.locale) private var locale
    let insert: (String) -> Void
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
                        Button("Stop recording", systemImage: "stop.fill") { capture?.cancel() }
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
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Insert") {
                        insert(text.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || capture != nil)
                }
            }
        }
        .onAppear { begin() }
        .onDisappear { capture?.cancel() }
        .onChange(of: phase) { if phase == .background { capture?.cancel() } }
    }

    private func begin() {
        guard capture == nil else { return }
        listening = false
        text = ""
        capture = Task {
            defer { capture = nil }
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
