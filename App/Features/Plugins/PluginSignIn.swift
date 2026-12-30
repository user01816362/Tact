import AuthenticationServices
import SwiftUI

struct PluginSignIn: View {
    @Environment(\.webAuthenticationSession) private var browser
    let address: String
    @Binding var signingIn: Bool
    let connected: (String) -> Void
    @State private var failed = false

    var body: some View {
        Button("Sign in with browser", systemImage: "person.badge.key") {
            failed = false
            signingIn = true
        }
        .disabled(PluginServer.url(address) == nil || signingIn)
        .task(id: signingIn) {
            guard signingIn else { return }
            defer { signingIn = false }
            do {
                let server = try await PluginAuthorization.discover(address)
                let client = try await server.register()
                try Task.checkCancellation()
                let login = PluginLogin(server: server, client: client)
                let callback = try await browser.authenticate(using: login.start,
                                                              callbackURLScheme: PluginAuthorization.scheme,
                                                              preferredBrowserSession: .ephemeral)
                let token = try await login.finish(callback)
                try Task.checkCancellation()
                connected(token)
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
        if signingIn { ProgressView() }
        if failed {
            Text("Browser sign-in didn’t finish. Retry or use a token if the service supports one.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}
