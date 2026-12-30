import AuthenticationServices
import SwiftUI

struct PluginSignIn: View {
    @Environment(\.webAuthenticationSession) private var browser
    let address: String
    @Binding var signingIn: Bool
    let connected: (PluginSession) -> Void
    @State private var failure: String?

    var body: some View {
        Button("Sign in with browser", systemImage: "person.badge.key") {
            failure = nil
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
            } catch ASWebAuthenticationSessionError.canceledLogin {
                failure = String(localized: "Sign-in cancelled")
            } catch MCPProtocol.Failure.unsupported {
                failure = String(localized: "This server does not offer compatible browser sign-in. Use an access token.")
            } catch {
                if !Task.isCancelled {
                    failure = String(localized: "Browser sign-in didn’t finish. Retry or use a token if the service supports one.")
                }
            }
        }
        if signingIn { ProgressView() }
        if let failure {
            Text(verbatim: failure)
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}
