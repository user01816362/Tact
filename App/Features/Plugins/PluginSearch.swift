import SwiftUI

struct PluginSearch: View {
    let owner: UUID
    @State private var query = ""
    @State private var search = ""
    @State private var entries: [PluginDirectory.Entry] = []
    @State private var seen = Set<String>()
    @State private var next: String?
    @State private var loading = false
    @State private var request = UUID()
    @State private var failed = false

    var body: some View {
        List {
            Section {
                if search.isEmpty {
                    Text("Enter at least three characters to search the public MCP Registry.")
                }
                ForEach(entries) { entry in
                    NavigationLink {
                        ServerEditor(owner: owner, draft: ServerDraft(entry: entry))
                    } label: {
                        PluginIcon(address: entry.icon)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: entry.name).font(.headline)
                            Text(verbatim: entry.publisher).font(.caption).foregroundStyle(.secondary)
                            Text(verbatim: entry.id).font(.caption.monospaced()).environment(\.layoutDirection, .leftToRight)
                            if !entry.summary.isEmpty {
                                Text(verbatim: entry.summary).font(.subheadline).lineLimit(3)
                            }
                        }
                    }
                }
                if loading {
                    ProgressView()
                } else if failed {
                    Button("Try again", systemImage: "arrow.clockwise") { fetch() }
                } else if !search.isEmpty {
                    if entries.isEmpty { Text("No matching HTTPS servers on this page.") }
                    if next != nil { Button("Load more") { fetch() } }
                }
            } footer: {
                Text("Registry listings come from third parties. Review the address and permissions before connecting. Some servers require a different sign-in method.")
            }
        }
        .navigationTitle("Find plugins")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Search server names")
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .onSubmit(of: .search) {
            search = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if search.count < 3 { search = "" }
            entries.removeAll()
            seen.removeAll()
            next = nil
            fetch()
        }
        .task(id: request) {
            guard loading, !search.isEmpty else { return }
            do {
                let page = try await PluginDirectory.search(search, cursor: next)
                try Task.checkCancellation()
                let existing = Set(entries.map(\.id))
                entries += page.entries.filter { !existing.contains($0.id) }
                if let cursor = page.next, seen.insert(cursor).inserted { next = cursor } else { next = nil }
            } catch {
                if Task.isCancelled { return }
                failed = true
            }
            loading = false
        }
    }

    private func fetch() {
        failed = false
        loading = !search.isEmpty
        request = UUID()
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
