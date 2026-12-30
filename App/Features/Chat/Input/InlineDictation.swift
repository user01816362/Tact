import SwiftUI

@MainActor @Observable
final class InlineDictation {
    var automatic = false
    var handsFree = false
    var awaitingReply: UUID?
    private(set) var host: String?
    private(set) var reviewing = false
    private(set) var uploading = false
    private var finishRequested = false
    private var approval: CheckedContinuation<Bool, Never>?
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
        handsFree = false
        awaitingReply = nil
        workspace.speech.stop()
        let token = UUID()
        recording = token
        original = draft.wrappedValue
        last = original
        listening = false
        automatic = false
        levels = Array(repeating: 0, count: levels.count)
        let service = workspace.data.transcription
        host = service?.endpoint == "local:coreml" ? "local:coreml" : service?.destination?.absoluteString
        reviewing = false
        uploading = false
        finishRequested = false
        capture = Task { [self] in
            do {
                let meter: @MainActor @Sendable (Double) -> Void = { [weak self] level in
                    guard let self, self.recording == token else { return }
                    self.listening = true
                    self.levels = Array(self.levels.dropFirst()) + [level]
                }
                let update: @MainActor @Sendable (String) -> Void = { [weak self] words in
                    guard let self, self.recording == token else { return }
                    self.replace(words, draft: draft)
                }
                if let service {
                    guard host != nil else { throw Provider.Failure.configuration }
                    let data = try await RemoteRecording.record(ready: { self.finishRequested }, meter: meter)
                    try Task.checkCancellation()
                    if service.endpoint == "local:coreml" {
                        guard let id = service.serviceID, workspace.data.localModels?.contains(service) == true
                        else { throw Provider.Failure.changed }
                        uploading = true
                        let words = try await LocalSpeechModel.recognize(data, modelURL: LocalSpeechModel.location(workspace.root, id))
                        try Task.checkCancellation()
                        guard workspace.data.transcription == service else { throw Provider.Failure.changed }
                        update(words)
                        if recording == token { stop() }
                        return
                    }
                    reviewing = true
                    let allowed = await withCheckedContinuation { approval = $0 }
                    guard allowed else { return }
                    try Task.checkCancellation()
                    guard recording == token, workspace.data.transcription == service else { throw Provider.Failure.changed }
                    let key = try workspace.speechKey(for: service)
                    uploading = true
                    let words = try await service.transcript(audio: data, token: key)
                    try Task.checkCancellation()
                    guard workspace.data.transcription == service else { throw Provider.Failure.changed }
                    update(words)
                } else {
                    let selected = workspace.data.dictationLocale.map { Locale(identifier: $0) } ?? locale
                    try await LiveDictation.listen(locale: selected, meter: meter, update: update)
                }
            } catch {
                if recording == token && !Task.isCancelled { workspace.issue = error.localizedDescription }
            }
            if recording == token && pending == nil { stop() }
        }
    }

    private func replace(_ words: String, draft: Binding<String>) {
        guard draft.wrappedValue == last else { stop(); return }
        listening = true
        let clean = words.trimmingCharacters(in: .whitespacesAndNewlines)
        let join = original.isEmpty || original.last?.isWhitespace == true || clean.isEmpty ? "" : " "
        let value = original + join + clean
        guard value != last else { return }
        last = value
        draft.wrappedValue = value
        revision += 1
    }

    func finishRecording() {
        if host == nil { stop() } else { finishRequested = true }
    }

    func upload() {
        approval?.resume(returning: true)
        approval = nil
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
        handsFree = false
        approval?.resume(returning: false)
        approval = nil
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
