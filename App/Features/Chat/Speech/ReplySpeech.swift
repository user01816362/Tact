import AVFoundation
import SwiftUI

@MainActor @Observable
final class ReplySpeech: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var completion: (@MainActor () -> Void)?
    private var utterance: AVSpeechUtterance?
    private(set) var playing: UUID?

    func read(_ text: String, id: UUID, voice: String?, completion: (@MainActor () -> Void)? = nil) {
        stop()
        guard !text.isEmpty else { return }
        let speech = AVSpeechUtterance(string: text)
        if let voice { speech.voice = AVSpeechSynthesisVoice(identifier: voice) }
        synthesizer.delegate = self
        self.completion = completion
        utterance = speech
        playing = id
        synthesizer.speak(speech)
    }

    func stop() {
        completion = nil
        playing = nil
        utterance = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance), completed: true)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance), completed: false)
    }

    private nonisolated func finish(_ key: ObjectIdentifier, completed: Bool) {
        Task { @MainActor [weak self] in
            guard let self, let current = self.utterance, ObjectIdentifier(current) == key else { return }
            let callback = self.completion
            self.completion = nil
            self.playing = nil
            self.utterance = nil
            if completed { callback?() }
        }
    }
}

struct ReadReplyButton: View {
    @Environment(Workspace.self) private var workspace
    let id: UUID
    let text: String

    var body: some View {
        if workspace.speech.playing == id {
            Button("Stop speaking", systemImage: "stop.fill") { workspace.speech.stop() }
        } else if !text.isEmpty {
            Button("Read aloud", systemImage: "speaker.wave.2") {
                workspace.speech.read(text, id: id, voice: workspace.data.replyVoice)
            }
        }
    }
}
