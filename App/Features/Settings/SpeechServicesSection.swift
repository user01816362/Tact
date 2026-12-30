import SwiftUI

struct SpeechServicesSection: View {
    @Environment(Workspace.self) private var workspace
    let select: (Transcription) -> Void

    var body: some View {
        Section {
            ForEach(workspace.data.speechServices ?? [], id: \.serviceID) { service in
                HStack {
                    Button { select(service) } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: service.name ?? service.model)
                            Text(verbatim: [service.destination?.host, service.model].compactMap { $0 }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.borderless)
                    Spacer()
                    if workspace.data.transcription == service {
                        Image(systemName: "checkmark").accessibilityLabel("Selected")
                    }
                    NavigationLink {
                        SpeechServiceEditor(original: service)
                    } label: {
                        Label("Edit", systemImage: "info.circle").labelStyle(.iconOnly)
                    }
                    .fixedSize()
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) {
                        do { try workspace.removeSpeechService(service) }
                        catch { workspace.issue = error.localizedDescription }
                    }
                }
            }
            NavigationLink {
                SpeechServiceEditor(original: nil)
            } label: {
                Label("Add transcription service", systemImage: "plus")
            }
        } header: {
            Text("Custom transcription")
        } footer: {
            Text("Use a compatible HTTPS service on your network or online. Each recording requires approval before upload.")
        }
    }
}

private struct SpeechServiceEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    let original: Transcription?
    @State private var serviceID = UUID()
    @State private var name = ""
    @State private var endpoint = ""
    @State private var model = ""
    @State private var key = ""
    @State private var error: String?

    private func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var service: Transcription {
        Transcription(endpoint: clean(endpoint), model: clean(model), serviceID: serviceID,
                      name: clean(name), requiresKey: !clean(key).isEmpty)
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
                TextField("Transcription URL", text: $endpoint)
                    .keyboardType(.URL)
                    .onChange(of: endpoint) { key = "" }
                TextField("Model ID", text: $model)
                SecureField("API key (optional)", text: $key)
            } footer: {
                Text("Enter the full upload URL. The service must accept multipart model and file fields with M4A audio and return JSON with a text field. Re-enter the key when editing.")
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            if let error { Text(error) }
            Button("Save") {
                do {
                    try workspace.saveSpeechService(service, replacing: original, key: clean(key))
                    dismiss()
                } catch { self.error = error.localizedDescription }
            }
            .disabled(clean(name).isEmpty || service.destination == nil || !service.validModel)
        }
        .navigationTitle("Custom transcription")
        .onAppear {
            guard let original, endpoint.isEmpty else { return }
            name = original.name ?? ""
            endpoint = original.endpoint
            model = original.model
        }
    }
}
