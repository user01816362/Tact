import SwiftUI

struct ProviderSettings: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var provider: Provider
    var showsCancel = false
    @State private var models: [String] = []
    @State private var loading = false
    @State private var token = ""
    @State private var errorText = ""

    var body: some View {
        Form {
            ProviderFieldsSection(provider: $provider, token: $token)
            ModelCatalogSection(
                provider: $provider,
                token: token,
                models: models,
                loading: loading,
                errorText: errorText,
                onFind: findModels
            )
            ProviderDataSection()
        }
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .onChange(of: provider.endpoint, initial: true) {
            models = []
            errorText = ""
            token = (try? provider.key()) ?? ""
        }
        .onChange(of: token) {
            models = []
            errorText = ""
        }
        .navigationTitle("Provider and model")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    do {
                        try provider.save(token)
                        workspace.data.provider = provider
                        workspace.save()
                        dismiss()
                    } catch {
                        errorText = error.localizedDescription
                    }
                }
                .disabled(provider.url == nil || provider.model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func findModels() {
        let account = provider
        let key = token
        loading = true
        errorText = ""
        Task {
            defer { loading = false }
            do {
                let result = try await account.models(token: key)
                if account.endpoint == provider.endpoint && key == token {
                    models = result
                    if result.isEmpty { errorText = "No models returned. Enter a model ID." }
                }
            } catch {
                guard account.endpoint == provider.endpoint && key == token else { return }
                errorText = "Couldn’t list models. Enter the model ID manually."
            }
        }
    }
}

private struct ProviderFieldsSection: View {
    @Environment(Workspace.self) private var workspace
    @Binding var provider: Provider
    @Binding var token: String

    var body: some View {
        Section {
            Menu {
                Button("OpenAI") {
                    provider = Provider(namespace: workspace.data.provider.namespace)
                }
                Button("Claude") {
                    provider = Provider(
                        namespace: workspace.data.provider.namespace,
                        endpoint: "https://api.anthropic.com/v1/chat/completions",
                        model: ""
                    )
                }
                Button("Gemini") {
                    provider = Provider(
                        namespace: workspace.data.provider.namespace,
                        endpoint: "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions",
                        model: ""
                    )
                }
            } label: {
                Label("Choose provider preset", systemImage: "chevron.up.chevron.down")
            }
            TextField("HTTPS endpoint", text: $provider.endpoint)
                .keyboardType(.URL)
            TextField("Model ID", text: $provider.model)
            Toggle("Stream agent responses", isOn: Binding(
                get: { provider.streamTools ?? true },
                set: { provider.streamTools = $0 }
            ))
            SecureField("API key", text: $token)
                .textContentType(.password)
        } header: {
            Text("Provider")
        } footer: {
            Text("Use an HTTPS endpoint and the model ID supported by your provider.")
        }
    }
}

private struct ModelCatalogSection: View {
    @Binding var provider: Provider
    let token: String
    let models: [String]
    let loading: Bool
    let errorText: String
    let onFind: () -> Void

    var body: some View {
        Section {
            Button(action: onFind) {
                if loading {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Finding models…")
                    }
                } else {
                    Label("Find models", systemImage: "magnifyingglass")
                }
            }
            .disabled(token.isEmpty || loading || provider.url == nil)

            if !models.isEmpty {
                Picker("Available model", selection: $provider.model) {
                    if !models.contains(provider.model) {
                        Text(provider.model.isEmpty ? String(localized: "Choose a model") : provider.model).tag(provider.model)
                    }
                    ForEach(models, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                .pickerStyle(.navigationLink)
            }

            if !errorText.isEmpty {
                Label(DisplayText.label(errorText), systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Model catalog")
        } footer: {
            Text("If the provider doesn’t expose a model list, enter its model ID above.")
        }
    }
}

private struct ProviderDataSection: View {
    var body: some View {
        Section("Data and credentials") {
            Text("Tact sends the agent instructions and completed messages to this endpoint. The API key stays in Keychain. Clear the key and save to remove it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
