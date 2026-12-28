import SwiftUI
import WebKit

struct ProfileBrowser: View {
    let id: UUID
    var initialURL: URL? = nil
    @State private var page: WebPage?
    @State private var address = ""
    @State private var requested: URL?
    @State private var error: String?
    @FocusState private var editing: Bool

    private var destination: URL? {
        let value = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        let input = value.contains("://") ? value : "https://" + value
        guard let url = URL(string: input), url.isBrowserPage else { return nil }
        return url
    }

    var body: some View {
        VStack(spacing: 0) {
            if let page, page.isLoading {
                ProgressView(value: page.estimatedProgress)
            }
            if let error {
                Text(error).foregroundStyle(.secondary).font(.footnote).padding()
            }
            if let page {
                WebView(page)
                    .webViewBackForwardNavigationGestures(.enabled)
                    .onChange(of: page.url) {
                        if !editing, let url = page.url { address = url.absoluteString }
                    }
            }
        }
        .navigationTitle("Browser")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let page { BrowserControls(page: page) }
        }
        .safeAreaBar(edge: .top, spacing: 4) {
            HStack {
                TextField("Website address", text: $address)
                    .focused($editing)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit(open)
                Button("Open website", systemImage: "arrow.forward.circle.fill", action: open)
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(destination == nil)
            }
            .padding(.leading, 16)
            .padding(.trailing, 4)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal)
            .padding(.vertical, 6)
            .tactContentWidth(880)
        }
        .onAppear {
            guard page == nil else { return }
            var configuration = WebPage.Configuration()
            configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: id)
            page = WebPage(configuration: configuration, navigationDecider: BrowserPolicy())
            requested = initialURL
            address = initialURL?.absoluteString ?? ""
            editing = initialURL == nil
        }
        .task(id: requested) {
            guard let page, let requested, requested.isBrowserPage else { return }
            do {
                for try await _ in page.load(URLRequest(url: requested)) { try Task.checkCancellation() }
            } catch {
                if !Task.isCancelled && (error as? URLError)?.code != .cancelled {
                    self.error = error.localizedDescription
                }
            }
        }
        .onDisappear { page?.stopLoading() }
    }

    private func open() {
        guard let destination else {
            error = String(localized: "Enter a domain or an HTTPS address without a username or password.")
            return
        }
        error = nil
        editing = false
        if requested == destination {
            page?.load(URLRequest(url: destination))
        } else {
            requested = destination
        }
    }
}

private struct BrowserPolicy: WebPage.NavigationDeciding {
    @MainActor
    func decidePolicy(for action: WebPage.NavigationAction,
                      preferences: inout WebPage.NavigationPreferences) async -> WKNavigationActionPolicy {
        action.request.url?.isBrowserPage == true ? .allow : .cancel
    }
}
