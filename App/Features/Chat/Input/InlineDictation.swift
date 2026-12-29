import SwiftUI

@MainActor @Observable
final class InlineDictation {
    var automatic = false
    private(set) var listening = false
    private(set) var levels = Array(repeating: 0.0, count: 9)
    private(set) var revision = 0
    private var recording: UUID?
    private var capture: Task<Void, Never>?
    private var pending: String?
    private var original = ""
    private var last = ""
    var active: Bool { recording != nil }
    var startedEmpty: Bool { original.isEmpty }

    func begin(locale: Locale, draft: Binding<String>, workspace: Workspace) {
        guard !active else { return }
        let token = UUID()
        recording = token
        original = draft.wrappedValue
        last = original
        listening = false
        automatic = false
        levels = Array(repeating: 0, count: levels.count)
        capture = Task {
            do {
                try await LiveDictation.listen(locale: locale) { [weak self] level in
                    guard let self, self.recording == token else { return }
                    self.levels = Array(self.levels.dropFirst()) + [level]
                } update: { [weak self] words in
                    guard let self, self.recording == token else { return }
                    guard draft.wrappedValue == self.last else { self.stop(); return }
                    self.listening = true
                    let clean = words.trimmingCharacters(in: .whitespacesAndNewlines)
                    let join = self.original.isEmpty || self.original.last?.isWhitespace == true || clean.isEmpty ? "" : " "
                    let value = self.original + join + clean
                    guard value != self.last else { return }
                    self.last = value
                    draft.wrappedValue = value
                    self.revision += 1
                }
            } catch {
                if recording == token && !Task.isCancelled { workspace.issue = error.localizedDescription }
            }
            if recording == token && pending == nil { stop() }
        }
    }

    func finishForSend() async -> Bool {
        guard let token = recording, let capture else { return false }
        pending = last
        capture.cancel()
        await capture.value
        guard recording == token else { return false }
        defer { stop() }
        return automatic && pending == last && !Task.isCancelled
    }

    func stop() {
        pending = nil
        recording = nil
        automatic = false
        capture?.cancel()
        capture = nil
    }

    func discard(_ draft: Binding<String>) {
        stop()
        if draft.wrappedValue == last { draft.wrappedValue = original }
    }
}
