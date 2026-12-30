import SwiftUI

struct OpenRouterSignIn: View {
    @Environment(\.dismiss) private var dismiss
    @State private var login = OpenRouterLogin()
    @State private var code = ""
    @State private var busy = false
    @State private var failed = false
    let accept: (String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Link("Continue to OpenRouter", destination: login.start)
                    SecureField("Authorization code", text: $code)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    if failed { Text("Sign-in failed. Open the link again for a new code.") }
                    Button("Connect") { busy = true }
                        .disabled(code.isEmpty)
                    if busy { ProgressView() }
                } footer: {
                    Text("Authorize Tact in your browser, then paste the one-time code here. Save the provider to keep its key in Keychain.")
                }
                .disabled(busy)
            }
            .navigationTitle("OpenRouter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .task(id: busy) {
                guard busy else { return }
                do {
                    let key = try await login.exchange(code.trimmingCharacters(in: .whitespacesAndNewlines))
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
}
