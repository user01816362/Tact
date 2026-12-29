import AVFoundation
import Speech
import SwiftUI

struct SpeechPreferences: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.locale) private var locale
    @State private var languages = [String]()
    @State private var voices = [AVSpeechSynthesisVoice]()

    var body: some View {
        if workspace.data.transcription == nil {
            Section("On-device dictation") {
                Picker("Language", selection: binding(\.dictationLocale)) {
                    Text("System language").tag(nil as String?)
                    ForEach(languages, id: \.self) { identifier in
                        Text(verbatim: label(identifier)).tag(Optional(identifier))
                    }
                }
                .pickerStyle(.menu)
            }
        }
        Section {
            Toggle("Read new replies aloud", isOn: Binding(
                get: { workspace.data.readReplies == true },
                set: {
                    binding(\.readReplies).wrappedValue = $0
                    if !$0 { workspace.speech.stop() }
                }
            ))
            Picker("Voice", selection: binding(\.replyVoice)) {
                Text("System voice").tag(nil as String?)
                ForEach(voices, id: \.identifier) { voice in
                    Text(verbatim: label(voice.language) + " · " + voice.name).tag(Optional(voice.identifier))
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("Spoken replies")
        } footer: {
            Text("Automatic reading applies to the open private chat. Use Read aloud in a message menu to listen to one reply.")
        }
        .task(id: locale.identifier) {
            let supported = await DictationTranscriber.supportedLocales
            languages = Set(supported.map(\.identifier)).sorted { label($0).localizedStandardCompare(label($1)) == .orderedAscending }
            voices = AVSpeechSynthesisVoice.speechVoices().sorted {
                (label($0.language), $0.name) < (label($1.language), $1.name)
            }
        }
    }

    private func label(_ code: String) -> String { locale.localizedString(forIdentifier: code) ?? code }

    private func binding<Value>(_ path: WritableKeyPath<Archive, Value>) -> Binding<Value> {
        Binding(get: { workspace.data[keyPath: path] }, set: { value in
            let previous = workspace.data[keyPath: path]
            workspace.data[keyPath: path] = value
            if !workspace.save() { workspace.data[keyPath: path] = previous }
        })
    }
}
