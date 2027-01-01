import SwiftUI

struct OpenRouterSignIn: View {
    @Environment(\.dismiss) private var dismiss
    @State private var login = OpenRouterLogin()
    @State private var receiver = LoopbackReceiver()
    @State private var browser = false
    @State private var opening = false
    @State private var code = ""
    @State private var busy = false
    @State private var failed = false
    let accept: (String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("Continue to OpenRouter", systemImage: "safari") { launch() }
                        .disabled(opening || busy)
                    if busy || opening { ProgressView() }
                    if failed { Text("Sign-in failed. Open the link again for a new code.") }
                }
                Section {
                    Link("Open in default browser", destination: login.start)
                    SecureField("Authorization code or callback URL", text: $code)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Button("Connect") { busy = true }
                        .disabled(code.isEmpty)
                } footer: {
                    Text("If automatic return fails, paste the callback from this sign-in or use the manual code. Save the provider to keep its key in Keychain.")
                }
                .disabled(busy || opening)
            }
            .sheet(isPresented: $browser, onDismiss: { receiver.stop() }) {
                AuthorizationBrowser(url: login.browserURL).ignoresSafeArea()
            }
            .onDisappear { if !browser { receiver.stop() } }
            .navigationTitle("OpenRouter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .task(id: busy) {
                guard busy else { return }
                do {
                    let input = code.trimmingCharacters(in: .whitespacesAndNewlines)
                    let value = input.contains("://") ? login.returnedCode(input) : input
                    guard let value else { throw Provider.Failure.configuration }
                    let key = try await login.exchange(value)
                    try Task.checkCancellation()
                    accept(key)
                    dismiss()
                } catch {
                    code = ""
                    login = OpenRouterLogin()
                    failed = true
                    busy = false
                }
            }
        }
    }

    private func launch() {
        opening = true
        failed = false
        receiver.start(target: login.callback) { ready in
            opening = false
            browser = ready
            failed = !ready
        } accept: { url in
            guard !busy, let value = login.returnedCode(url) else { return false }
            receiver.stop()
            browser = false
            code = value
            busy = true
            return true
        }
    }
}
