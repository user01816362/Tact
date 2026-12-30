import SwiftUI

struct DictationSettings: View {
    @Environment(Workspace.self) private var workspace

    var body: some View {
        List {
            Button {
                apply(nil)
            } label: {
                HStack {
                    Text("On this device")
                    Spacer()
                    if workspace.data.transcription == nil { Image(systemName: "checkmark") }
                }
            }
            LocalSpeechSection { apply($0) }
            SpeechServicesSection { apply($0) }
            Section {
                ForEach(workspace.data.orderedProviders(active: workspace.data.transcription?.endpoint), id: \.endpoint) { account in
                    let active = workspace.data.transcription
                    NavigationLink(value: account.endpoint) {
                        VStack(alignment: .leading) {
                            Text(verbatim: account.displayName)
                            if active?.serviceID == nil, active?.endpoint == account.endpoint, let active {
                                Label(active.model, systemImage: "checkmark").font(.caption)
                            }
                        }
                    }
                }
            } header: {
                Text("Saved providers")
            } footer: {
                Text("Choose a transcription model only if your provider supports audio/transcriptions. The catalog may include chat models. Audio leaves this device only when you tap Upload. Provider charges may apply.")
            }
            SpeechPreferences()
        }
        .navigationDestination(for: String.self) { endpoint in
            if let provider = workspace.data.connections.first(where: { $0.endpoint == endpoint }) {
                SpeechModelPicker(provider: provider, select: apply)
            }
        }
        .navigationTitle("Voice and dictation")
    }

    private func apply(_ value: Transcription?) {
        let previous = workspace.data.transcription
        workspace.data.transcription = value
        if !workspace.save() { workspace.data.transcription = previous }
    }
}

private struct SpeechModelPicker: View {
    @Environment(\.dismiss) private var dismiss
    let provider: Provider
    let select: (Transcription) -> Void

    var body: some View {
        LiveModelList(provider: provider, token: (try? provider.key()) ?? "", chatOnly: false) { model in
            select(Transcription(endpoint: provider.endpoint, model: model.id))
            dismiss()
        }
    }
}
