import SwiftUI

struct ProviderEditor: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State var provider: Provider
    let original: String?
    @State private var verifyLogin = false
    @State private var hubLogin = false
    @State private var signingIn = false
    @State private var key = ""
    @State private var errorMessage = ""
    @State private var loaded = false
    @State private var choosing = false
    @State private var catalog: [ModelInfo]?
    @State private var request: UUID?

    private var token: String {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return workspace.proxyAccess.client?.isManagementKey(value) == true ? "" : value
    }

    private var normalized: Provider? {
        guard let url = Provider.chatEndpoint(provider.endpoint) else { return nil }
        var value = provider
        if value.endpoint != url {
            value.endpoint = url
            if let selected = provider.selectedModel { value.select(selected) }
        }
        value.model = value.model.trimmingCharacters(in: .whitespacesAndNewlines)
        return value
    }

    private var incompatible: Bool {
        guard let model = normalized?.model else { return false }
        return catalog?.first(where: { $0.id == model })?.chatCompatible == false
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Provider name").font(.caption).foregroundStyle(.secondary)
                    TextField("Provider name", text: Binding(
                        get: { provider.name ?? "" }, set: { provider.name = $0 }
                    ), prompt: Text("Enter a provider name"))
                }
                TextField("HTTPS endpoint", text: Binding(
                    get: { provider.endpoint },
                    set: { next in
                        // A credential must never follow an edit to a different destination.
                        if next != provider.endpoint {
                            resetDiscovery()
                            key = ""
                            provider.model = ""
                            provider.endpoint = next
                        }
                    }
                ), axis: .vertical)
                .keyboardType(.URL)
                .environment(\.layoutDirection, .leftToRight)
                if normalized?.endpoint == ProviderService.openRouter.endpoint {
                    Button("Sign in with OpenRouter") { signingIn = true }
                        .disabled(request != nil)
                }
                if normalized?.endpoint == ProviderService.huggingFace.endpoint {
                    Button("Sign in with Hugging Face") { hubLogin = true }.disabled(request != nil)
                }
                SecureField("API key", text: $key).textContentType(.password)
                    .onChange(of: key) {
                        resetDiscovery()
                        if verifyLogin && (normalized?.service == .openRouter || normalized?.service == .huggingFace) { request = UUID() }
                        verifyLogin = false
                    }
                if !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && token.isEmpty {
                    Text("Use the chat API key here. Management keys cannot be used for chat.").foregroundStyle(.red)
                }
                Button("Verify") {
                    resetDiscovery()
                    request = UUID()
                }
                .disabled(normalized == nil || token.isEmpty || request != nil)
                if request != nil { ProgressView("Finding models…") }
                if let catalog {
                    LabeledContent("Models found", value: catalog.count.formatted())
                    if provider.model.isEmpty {
                        Text("Catalog connected. Choose a model because this service does not identify chat models.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if !errorMessage.isEmpty { Text(DisplayText.label(errorMessage)).foregroundStyle(.red) }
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
                TextField("Model ID", text: $provider.model)
                    .environment(\.layoutDirection, .leftToRight)
                Button { choosing = true } label: {
                    Label("Choose model", systemImage: "list.bullet")
                }
                .disabled(normalized == nil || token.isEmpty || request != nil)
                if incompatible {
                    Text("This provider lists the selected model without chat support. Choose another model.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                ModelOptions(provider: $provider)
            } header: {
                Text("Model")
            } footer: {
                Text("Verify loads the model list without sending a chat. To save offline, enter the model ID yourself.")
            }
            if normalized?.endpoint == ProviderService.openRouter.endpoint && !token.isEmpty {
                ProviderCredits(token: token)
            }
            if !workspace.canChangeConnections {
                Text("Finish active replies before saving provider changes.").font(.footnote)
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
                        try workspace.saveConnection(account, token: token, replacing: original)
                        dismiss()
                    } catch { errorMessage = error.localizedDescription }
                }
                .disabled(!workspace.canChangeConnections || token.isEmpty || request != nil || incompatible || normalized?.model.isEmpty != false)
            }
        }
        .sheet(isPresented: $hubLogin) {
            HubSignIn { value in
                guard normalized?.endpoint == ProviderService.huggingFace.endpoint else { return }
                verifyLogin = value != key
                key = value
                if !verifyLogin { request = UUID() }
            }
        }
        .sheet(isPresented: $signingIn) {
            OpenRouterSignIn { value in
                guard normalized?.endpoint == ProviderService.openRouter.endpoint else { return }
                verifyLogin = value != key
                key = value
                if !verifyLogin { request = UUID() }
            }
        }
        .task(id: request) {
            guard let id = request, let account = normalized else { return }
            await verify(account, id: id)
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
                LiveModelList(provider: account, token: token, initialModels: catalog) { model in
                    provider = account
                    provider.select(model)
                    choosing = false
                }
            }
        }
    }

    private func resetDiscovery() {
        request = nil
        catalog = nil
        errorMessage = ""
    }

    private func verify(_ account: Provider, id: UUID) async {
        defer { if request == id { request = nil } }
        do {
            let models = try await account.models(token: token)
            guard !Task.isCancelled, request == id, normalized?.endpoint == account.endpoint else { return }
            guard !models.isEmpty else {
                errorMessage = String(localized: "No models returned. Enter a model ID.")
                return
            }
            provider.endpoint = account.endpoint
            catalog = models
            let current = provider.model.trimmingCharacters(in: .whitespacesAndNewlines)
            if let match = models.first(where: { $0.id == current }) {
                provider.select(match)
            } else if current.isEmpty {
                if let suggestion = ModelInfo.suggestedChat(in: models) {
                    provider.select(suggestion)
                }
            } else {
                errorMessage = String(localized: "This model ID is missing from the list. Choose another or keep the manual ID.")
            }
        } catch {
            guard !Task.isCancelled, request == id else { return }
            errorMessage = error.localizedDescription
        }
    }
}
