import SwiftUI

struct ProxySignIn: View {
    @Environment(Workspace.self) private var workspace
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var secret = ""
    @State private var provider = "antigravity"
    @State private var plugin = ""
    @State private var editor = false

    private var access: ProxyAccess { workspace.proxyAccess }
    private let services = ["antigravity", "claude", "codex", "copilot", "devin", "kimi", "kimi-ai", "meta", "xai"]

    var body: some View {
        NavigationStack {
            Form {
                if let client = access.client {
                    Section {
                        Text(verbatim: client.origin.absoluteString).font(.callout.monospaced())
                        if access.quotaBlocked {
                            Label("Connected with a quota limit", systemImage: "clock.badge.exclamationmark")
                        } else if access.completed {
                            Label("Account connected", systemImage: "checkmark.circle")
                        }
                        Button("Configure chat provider", systemImage: "bubble.left") { editor = true }
                            .disabled(access.refreshed == nil || access.challenge != nil || !workspace.canChangeConnections)
                    } footer: {
                        Text("Chat uses a separate proxy API key. Never enter your management key in the chat provider editor.")
                    }
                    if let challenge = access.challenge {
                        ProxyAuthorization(access: access, challenge: challenge).id(challenge.state)
                    } else {
                        signIn
                        ProxyAccountsSection(access: access)
                    }
                } else { connection }
                if access.busy { ProgressView() }
                if let message = access.message { Text(message).foregroundStyle(.secondary) }
                if let retry = access.retryAt, retry > .now {
                    LabeledContent("Retry after") { Text(retry, style: .time) }
                }
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .navigationTitle("CLIProxyAPI")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $editor) {
                if let url = access.client?.origin.appending(path: "v1/chat/completions") {
                    let saved = workspace.data.connections.first { $0.endpoint == url.absoluteString }
                    ProviderEditor(provider: saved ?? Provider(namespace: workspace.data.provider.namespace,
                                                                 endpoint: url.absoluteString, name: "CLIProxyAPI"),
                                   original: saved?.endpoint)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { if access.client == nil { dismiss() } else { access.close() } }
                }
                if access.client != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Minimize sign-in", systemImage: "arrow.down.right.and.arrow.up.left") {
                            access.minimized = true
                            dismiss()
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled(access.client != nil)
        .onAppear { access.minimized = false }
        .onChange(of: access.generation) { dismiss() }
    }

    private var connection: some View {
        Section {
            TextField("https://proxy.example.com", text: $address)
                .keyboardType(.URL).environment(\.layoutDirection, .leftToRight)
                .onChange(of: address) { secret = "" }
            SecureField("Management key", text: $secret).textContentType(.password)
            Button("Connect") {
                let value = secret
                secret = ""
                Task { await access.connect(address: address.trimmingCharacters(in: .whitespacesAndNewlines), key: value) }
            }
            .disabled(secret.isEmpty || address.isEmpty)
        } header: {
            Text("Trusted CLIProxyAPI v8 server")
        } footer: {
            Text("Only connect to a server you administer. Enter its HTTPS origin without a path. Tact keeps the management key in this profile’s memory for up to 15 minutes. Close clears it.")
        }
    }

    private var signIn: some View {
        Section {
            Picker("Provider", selection: $provider) {
                ForEach(services, id: \.self) { Text(verbatim: $0).tag($0) }
                Text("Server plugin").tag("")
            }
            if provider.isEmpty { TextField("Plugin provider ID", text: $plugin) }
            Button("Start sign-in", systemImage: "person.badge.key") {
                let name = provider.isEmpty ? plugin : provider
                Task { await access.start(name) }
            }
            .disabled(!access.available || access.refreshed == nil || (provider.isEmpty && plugin.isEmpty))
        } footer: {
            Text("Available methods depend on your server. The proxy stores and renews the provider credential.")
        }
    }
}
