import AVFoundation
import SwiftUI

@MainActor @Observable
final class ReplySpeech: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var utterance: AVSpeechUtterance?
    private(set) var playing: UUID?

    func read(_ text: String, id: UUID, voice: String?) {
        stop()
        guard !text.isEmpty else { return }
        let speech = AVSpeechUtterance(string: text)
        if let voice { speech.voice = AVSpeechSynthesisVoice(identifier: voice) }
        synthesizer.delegate = self
        utterance = speech
        playing = id
        synthesizer.speak(speech)
    }

    func stop() {
        playing = nil
        utterance = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        finish(ObjectIdentifier(utterance))
    }

    private nonisolated func finish(_ key: ObjectIdentifier) {
        Task { @MainActor [weak self] in
            guard let self, let current = self.utterance, ObjectIdentifier(current) == key else { return }
            self.playing = nil
            self.utterance = nil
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
