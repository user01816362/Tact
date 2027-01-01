import SwiftUI

struct PluginSearch: View {
    let owner: UUID
    let servers: [PluginServer]
    @Binding var query: String
    @State private var entries: [PluginDirectory.Entry] = []
    @State private var seen = Set<String>()
    @State private var next: String?
    @State private var loading = true
    @State private var request = UUID()
    @State private var currentTerm: String?

    private struct Request: Hashable {
        let term: String
        let revision: UUID
    }
    @State private var failed = false

    private var search: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        Section {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search plugins", text: $query)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                if !query.isEmpty {
                    Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                }
            }
            if servers.count >= PluginServer.maximumServers {
                Text("Remove an installed plugin to add another.").foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                let saved = servers.first { $0.endpoint == entry.id }
                NavigationLink {
                    ServerEditor(owner: owner, draft: saved.map { ServerDraft($0) } ?? ServerDraft(entry: entry),
                                 listing: saved == nil ? entry : nil)
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        PluginIcon(address: entry.icon, publisher: entry.publisher)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: entry.name).font(.headline)
                            Text(verbatim: entry.publisher).font(.caption).foregroundStyle(.secondary)
                            if let domain = URL(string: entry.id)?.host {
                                Text(verbatim: domain).font(.caption.monospaced()).foregroundStyle(.secondary)
                            }
                            if !entry.summary.isEmpty {
                                Text(verbatim: entry.summary).font(.subheadline).lineLimit(3)
                            }
                            if saved != nil { Label("Installed", systemImage: "checkmark") }
                        }
                    }
                }
                .disabled(saved == nil && servers.count >= PluginServer.maximumServers)
            }
            if loading {
                ProgressView()
            } else if failed {
                Button("Try again", systemImage: "arrow.clockwise") { request = UUID() }
            } else {
                if entries.isEmpty { Text("No matching HTTPS servers on this page.") }
                if next != nil { Button("Load more") { request = UUID() } }
            }
        } footer: {
            Text("Registry listings come from third parties. Review the address and permissions before connecting. Some servers require a different sign-in method.")
        }
        .task(id: Request(term: search, revision: request)) {
            if currentTerm != search {
                currentTerm = search
                next = nil
                seen = []
                entries = []
                loading = true
                if !search.isEmpty {
                    do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                }
            }
            await fetch()
        }
    }

    private func fetch() async {
        let term = search
        loading = true
        failed = false
        do {
            let page = try await PluginDirectory.search(term, cursor: next)
            guard !Task.isCancelled, term == search else { return }
            let existing = Set(entries.map(\.id))
            entries += page.entries.filter { !existing.contains($0.id) }
            if let cursor = page.next, seen.insert(cursor).inserted { next = cursor } else { next = nil }
        } catch {
            guard !Task.isCancelled, term == search else { return }
            failed = true
        }
        loading = false
    }
}

private extension ServerDraft {
    init(entry: PluginDirectory.Entry) {
        self.init()
        name = entry.name
        endpoint = entry.id
        icon = entry.icon
    }
}
