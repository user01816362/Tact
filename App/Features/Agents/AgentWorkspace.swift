import SwiftUI
import WebKit
import QuickLook

struct AgentWorkspace: View {
    @Environment(Workspace.self) private var workspace
    let agent: Agent
    @State private var files: [URL] = []
    @State private var selected: URL?
    @State private var address = ""
    @State private var failure = ""

    var body: some View {
        List {
            NavigationLink("Connections") { ConnectionsView(agent: agent) }
            Section("Browser") {
                TextField("https://", text: $address)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                if let url = URL(string: address), url.scheme == "https", url.host != nil {
                    NavigationLink("Open in \(agent.name)’s browser") {
                        ProfileBrowser(id: agent.id, url: url)
                            .navigationTitle(url.host ?? "")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            }
            Section("Files and memory") {
                if !failure.isEmpty { Text(failure) }
                if files.isEmpty { Text("No files yet").foregroundStyle(.secondary) }
                ForEach(files, id: \.self) { url in
                    HStack {
                        Button(url.lastPathComponent) { selected = url }
                        Spacer()
                        ShareLink(item: url)
                    }.buttonStyle(.borderless)
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            do {
                                try FileManager.default.removeItem(at: url)
                                load()
                            } catch { failure = error.localizedDescription }
                        }
                    }
                }
            }
        }
        .quickLookPreview($selected)
        .navigationTitle(agent.name)
        .onAppear { load() }
    }

    private func load() {
        do {
            let tools = AgentTools(id: agent.id, base: workspace.root)
            let names = try tools.execute("list_files", args: [:])
            files = names.split(separator: "\n").map { tools.root.appending(path: String($0)) }
            failure = ""
        } catch { failure = error.localizedDescription }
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
