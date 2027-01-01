import SwiftUI

struct HubSignIn: View {
    @Environment(\.dismiss) private var dismiss
    @State private var client = ""
    @State private var browser = false
    @State private var working = false
    @State private var code: HubLogin.Code?
    @State private var failed = false
    let accept: (String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Public client ID", text: $client)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().disabled(working)
                    if let code {
                        Text(verbatim: code.user_code).font(.title2.monospaced()).textSelection(.enabled)
                        Button("Authorize in browser", systemImage: "safari") { browser = true }
                        Link("Open in default browser", destination: code.verification_uri)
                    }
                    if working { ProgressView() }
                    else { Button("Connect") { working = true }.disabled(client.isEmpty) }
                    if failed { Text("Sign-in failed. Check the public client and request a new code.") }
                } footer: {
                    Text("Use your own Hugging Face public OAuth client with device flow and inference-api access. Check the requested permissions in your browser. Sign in again when the token expires.")
                }
            }
            .sheet(isPresented: $browser) {
                if let code { AuthorizationBrowser(url: code.verification_uri).ignoresSafeArea() }
            }
            .navigationTitle("Hugging Face")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task(id: working) {
                guard working else { return }
                failed = false
                do {
                    let challenge = try await HubLogin.begin(client: client)
                    try Task.checkCancellation()
                    code = challenge
                    let key = try await HubLogin.exchange(challenge, client: client)
                    try Task.checkCancellation()
                    browser = false
                    accept(key)
                    dismiss()
                } catch {
                    browser = false
                    code = nil
                    working = false
                    failed = true
                }
            }
        }
    }
}
