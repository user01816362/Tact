import SwiftUI

struct ProviderSettings: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var provider: Provider
    @State private var token = ""
    @State private var errorText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Chat Completions") {
                    TextField("HTTPS endpoint", text: $provider.endpoint).keyboardType(.URL)
                    TextField("Model", text: $provider.model)
                    SecureField("API key", text: $token)
                    Button("Use OpenAI defaults") { provider = Provider() }
                }
                Section {
                    Text("Sending shares the agent instructions and completed conversation with this endpoint. Keys stay in Keychain. Clear the key and save to remove it.")
                    if !errorText.isEmpty { Text(errorText).foregroundStyle(.red) }
                }
            }
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .onChange(of: provider.endpoint, initial: true) {
                token = (try? provider.key()) ?? ""
            }
            .navigationTitle("Provider")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try provider.save(token)
                            workspace.data.provider = provider
                            workspace.save()
                            dismiss()
                        } catch { errorText = error.localizedDescription }
                    }.disabled(provider.url == nil || provider.model.isEmpty)
                }
            }
        }
    }
}
