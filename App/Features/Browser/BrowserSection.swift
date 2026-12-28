import SwiftUI
import WebKit

struct BrowserSection: View {
    @Binding var destination: URL?
    @State private var address = ""

    private var page: URL? {
        let value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let input = value.contains("://") ? value : "https://" + value
        guard let url = URL(string: input), url.isBrowserPage else { return nil }
        return url
    }

    var body: some View {
        Section("Browser") {
            HStack {
                Image(systemName: "safari").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Website address", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit { destination = page }
                Button("Open website", systemImage: "arrow.right.circle.fill") { destination = page }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .font(.title2)
                    .disabled(page == nil)
            }
            if !address.isEmpty && page == nil {
                Text("Enter a domain or an HTTPS address without a username or password.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

extension View {
    func browserDestination(_ selection: Binding<URL?>, storeID: UUID) -> some View {
        navigationDestination(item: selection) { url in
            ProfileBrowser(id: storeID, url: url)
                .navigationTitle(url.host ?? String(localized: "Browser"))
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ProfileBrowser: UIViewRepresentable {
    let id: UUID
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: id)
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {}
}

extension URL {
    var isBrowserPage: Bool {
        scheme?.lowercased() == "https" && host?.isEmpty == false && user == nil && password == nil
    }
}
