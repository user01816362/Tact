import SwiftUI

struct ProviderEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var provider: Provider
    let original: String?
    @State private var key = ""
    @State private var errorMessage = ""
    @State private var loaded = false
    @State private var choosing = false

    private var normalized: Provider? {
        guard let url = Provider.chatEndpoint(provider.endpoint) else { return nil }
        var value = provider
        value.endpoint = url
        return value
    }

    var body: some View {
        Form {
            Section {
                TextField("Provider name", text: Binding(
                    get: { provider.name ?? "" }, set: { provider.name = $0 }
                ), prompt: Text(provider.displayName))
                TextField("HTTPS endpoint", text: Binding(
                    get: { provider.endpoint },
                    set: { next in
                        // A credential must never follow an edit to a different destination.
                        if next != provider.endpoint {
                            key = ""
                            provider.model = ""
                            provider.endpoint = next
                        }
                    }
                ), axis: .vertical)
                .keyboardType(.URL)
                .environment(\.layoutDirection, .leftToRight)
                SecureField("API key", text: $key).textContentType(.password)
            } header: {
                Text("Connection")
            } footer: {
                if let connection = normalized {
                    Text(verbatim: connection.endpoint).textSelection(.enabled)
                } else {
                    Text("Enter an HTTPS base URL or a full chat completions endpoint.")
                }
            }
            Section {
                Button { choosing = true } label: {
                    LabeledContent("Model", value: provider.model.isEmpty ? String(localized: "Find models") : provider.model)
                }
                .disabled(normalized == nil || key.isEmpty)
                ModelOptions(provider: $provider)
            } footer: {
                Text("Model lists come from the selected service. If discovery is unavailable you can enter the ID in the picker.")
            }
            Section("Requests") {
                Toggle("Stream agent responses", isOn: Binding(
                    get: { provider.streamTools ?? true }, set: { provider.streamTools = $0 }
                ))
                if !Provider.presetEndpoints.contains(where: { $0.endpoint == normalized?.endpoint }) {
                    Toggle("Request streaming usage", isOn: Binding(
                        get: { provider.streamUsage == true }, set: { provider.streamUsage = $0 }
                    ))
                }
            }
            if !errorMessage.isEmpty { Text(DisplayText.label(errorMessage)).foregroundStyle(.red) }
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .navigationTitle(original == nil ? String(localized: "Add provider") : String(localized: "Edit provider"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    guard var account = normalized else { return }
                    account.name = account.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                    do {
                        try workspace.saveConnection(account, token: key, replacing: original)
                        dismiss()
                    } catch { errorMessage = error.localizedDescription }
                }
                .disabled(workspace.running != nil || key.isEmpty || normalized == nil || provider.model.isEmpty)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if original != nil {
                do { key = try provider.key() }
                catch { errorMessage = error.localizedDescription }
            }
        }
        .navigationDestination(isPresented: $choosing) {
            if let account = normalized {
                LiveModelList(provider: account, token: key) { model in
                    provider = account
                    provider.select(model)
                    choosing = false
                }
            }
        }
    }
}
