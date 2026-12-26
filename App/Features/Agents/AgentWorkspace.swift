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

    private var secureURL: URL? {
        guard let url = URL(string: address), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ConnectionsView(agent: agent)
                } label: {
                    Label("Connections", systemImage: "link")
                }
            } header: {
                Text("Agent")
            } footer: {
                Text("This workspace belongs to \(agent.name) in the active profile.")
            }

            Section {
                TextField("HTTPS address", text: $address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                if let secureURL {
                    NavigationLink {
                        ProfileBrowser(id: agent.id, url: secureURL)
                            .navigationTitle(secureURL.host ?? "Browser")
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label("Open agent browser", systemImage: "safari")
                    }
                }
            } header: {
                Text("Browser")
            } footer: {
                Text("Site data is kept separately for this agent.")
            }

            Section {
                if !failure.isEmpty {
                    Label(failure, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if files.isEmpty {
                    ContentUnavailableView(
                        "No files or memories",
                        systemImage: "folder",
                        description: Text("Files created or remembered by this agent will appear here.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(files, id: \.self) { url in
                        AgentFileRow(file: url) { selected = url }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    do {
                                        try FileManager.default.removeItem(at: url)
                                        load()
                                    } catch {
                                        failure = error.localizedDescription
                                    }
                                }
                            }
                    }
                }
            } header: {
                Text("Files and memory")
            } footer: {
                Text("These items are available only to this agent’s tools and browser workspace.")
            }
        }
        .listStyle(.insetGrouped)
        .quickLookPreview($selected)
        .navigationTitle(agent.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Refresh files", systemImage: "arrow.clockwise") { load() }
            }
        }
        .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        .onAppear(perform: load)
        .refreshable { load() }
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

private struct AgentFileRow: View {
    let file: URL
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                Label(file.lastPathComponent, systemImage: "doc.text")
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ShareLink(item: file) {
                Image(systemName: "square.and.arrow.up")
                    .frame(width: 36, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Share \(file.lastPathComponent)")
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
