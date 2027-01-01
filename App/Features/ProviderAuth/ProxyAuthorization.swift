import SwiftUI

struct ProxyAuthorization: View {
    let access: ProxyAccess
    let challenge: ProxyChallenge
    @State private var receiver = LoopbackReceiver()
    @State private var showing = false
    @State private var opening = false
    @State private var manual = false
    @State private var pasted = ""

    var body: some View {
        Section {
            LabeledContent("Provider", value: access.provider)
            if let device = challenge.user_code {
                Text(verbatim: device).font(.title2.monospaced()).textSelection(.enabled)
            }
            if !access.submitted {
                Button("Open sign-in page", systemImage: "safari", action: launch)
                    .disabled(opening || !access.available)
                Text(verbatim: challenge.url.host ?? "").font(.caption).foregroundStyle(.secondary)
                Link("Open in default browser", destination: challenge.url)
                if challenge.redirect != nil && challenge.flow != "device" {
                    DisclosureGroup("Paste callback URL", isExpanded: $manual) {
                        SecureField("Complete callback URL", text: $pasted)
                            .keyboardType(.URL).environment(\.layoutDirection, .leftToRight)
                        Button("Submit callback") {
                            let input = pasted
                            pasted = ""
                            Task { await access.submit(input) }
                        }
                        .disabled(pasted.isEmpty || !access.available)
                    }
                }
            }
            if access.awaitingAdoption { Text("Account saved. Waiting for the proxy to activate it.") }
            if let date = access.deadline {
                LabeledContent("Waiting for confirmation") { Text(date, style: .timer).monospacedDigit() }
            }
            Button("Cancel sign-in", role: .destructive) { receiver.stop(); access.cancel() }
        } footer: {
            Text("Check the sign-in domain. If the browser stops at localhost, copy the complete address and paste it here. Never paste your password or an access token.")
        }
        .sheet(isPresented: $showing, onDismiss: { receiver.stop() }) {
            AuthorizationBrowser(url: challenge.url).ignoresSafeArea()
        }
        .onDisappear { if !showing { receiver.stop() } }
    }

    private func launch() {
        guard let target = challenge.loopback else { showing = true; return }
        opening = true
        receiver.start(target: target) { ready in
            opening = false
            manual = !ready
            showing = ready
        } accept: { input in
            guard access.available, !access.submitted, access.challenge?.state == challenge.state, challenge.code(from: input) != nil else { return false }
            showing = false
            receiver.stop()
            Task { await access.submit(input) }
            return true
        }
    }
}
