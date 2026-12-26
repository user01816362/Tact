import SwiftUI

struct ProviderSettings: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @Environment(Profiles.self) private var profiles
    @State var provider: Provider
    @State private var models: [String] = []
    @State private var loading = false
    @State private var token = ""
    @State private var errorText = ""

    var body: some View {
        NavigationStack {
            Form {
                NavigationLink { ProfileSettings() } label: {
                    Label(profiles.name, systemImage: "person.crop.circle")
                }
                Section("Chat Completions") {
                    TextField("HTTPS endpoint", text: $provider.endpoint).keyboardType(.URL)
                    TextField("Model", text: $provider.model)
                    SecureField("API key", text: $token)
                    Menu("Provider presets") {
                        Button("OpenAI") { provider = Provider(namespace: workspace.data.provider.namespace) }
                        Button("Claude") { provider = Provider(namespace: workspace.data.provider.namespace, endpoint: "https://api.anthropic.com/v1/chat/completions", model: "") }
                        Button("Gemini") { provider = Provider(namespace: workspace.data.provider.namespace, endpoint: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", model: "") }
                    }
                    Button(loading ? "Checking models…" : "Find models") {
                        let account = provider
                        let key = token
                        loading = true
                        errorText = ""
                        Task {
                            defer { loading = false }
                            do {
                                let result = try await account.models(token: key)
                                if account.endpoint == provider.endpoint && key == token { models = result }
                            } catch { errorText = "Couldn’t list models. Enter the model ID manually." }
                        }
                    }.disabled(token.isEmpty || loading || provider.url == nil)
                    if !models.isEmpty {
                        Menu("Choose model") {
                            ForEach(models, id: \.self) { id in Button(id) { provider.model = id } }
                        }
                    }
                }
                Section {
                    Text("Sending shares the agent instructions and completed conversation with this endpoint. Keys stay in Keychain. Clear the key and save to remove it.")
                    if !errorText.isEmpty { Text(errorText).foregroundStyle(.red) }
                }
            }
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .onChange(of: provider.endpoint, initial: true) {
                models = []
                token = (try? provider.key()) ?? ""
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Menu(profiles.name, systemImage: "person.crop.circle") {
                        ForEach(profiles.entries) { entry in
                            Button(entry.name + (profiles.status(entry.id).isEmpty ? "" : " · " + profiles.status(entry.id))) {
                                profiles.select(entry.id)
                            }
                        }
                    }
                }
            }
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
