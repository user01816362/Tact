import SwiftUI

struct SystemsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var search = "linux"
    @State private var official: [RegistryImageSource] = []
    @State private var loading = true
    @State private var partial = false
    @State private var failure = ""
    @State private var searchID = UUID()

    private var savedSources: [RegistryImageSource] { workspace.data.registrySources ?? [] }

    var body: some View {
        List {
            Section {
                NavigationLink { GuestConsole() } label: {
                    Label("Local Linux", systemImage: "cpu")
                }
            }
            Section {
                if loading {
                    ProgressView("Searching official image repositories")
                } else if !failure.isEmpty {
                    Label(DisplayText.label(failure), systemImage: "exclamationmark.circle")
                        .foregroundStyle(.secondary)
                    Button("Try again") {
                        let id = UUID()
                        searchID = id
                        Task { await discover(id: id) }
                    }
                } else if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Search by distribution or repository name.").foregroundStyle(.secondary)
                } else if official.isEmpty {
                    Text("No matching repositories").foregroundStyle(.secondary)
                } else {
                    if partial { Text("Some results couldn’t load. Pull to refresh.") }
                    ForEach(official) { source in
                        NavigationLink {
                            SystemImageSettingsView(source: source)
                        } label: {
                            RegistryImageSourceRow(source: source)
                        }
                    }
                }
            } header: {
                Text("Official Docker Hub results")
            }

            Section {
                ForEach(savedSources) { source in
                    NavigationLink {
                        SystemImageSettingsView(source: source)
                    } label: {
                        RegistryImageSourceRow(source: source)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            workspace.data.registrySources?.removeAll { $0.id == source.id }
                            workspace.save()
                        }
                    }
                }
                NavigationLink {
                    RegistrySourceEditor { source in
                        if !savedSources.contains(where: { $0.id == source.id }) {
                            workspace.data.registrySources = savedSources + [source]
                            workspace.save()
                        }
                    }
                } label: {
                    Label("Add registry source", systemImage: "plus")
                }
            } header: {
                Text("Saved registry sources")
            }

            NavigationLink { SavedImages() } label: {
                Label("Saved images", systemImage: "archivebox")
            }
            NavigationLink { ImageImport() } label: {
                Label("Import system image", systemImage: "square.and.arrow.down")
            }
            SourceList()
        }
        .searchable(text: $search, prompt: "Search operating systems")
        .navigationTitle("Operating systems")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        .task(id: search) {
            let id = UUID()
            searchID = id
            loading = true
            do { try await Task.sleep(for: .milliseconds(300)) }
            catch { return }
            await discover(id: id)
        }
        .refreshable {
            let id = UUID()
            searchID = id
            await discover(id: id)
        }
    }

    private func discover(id: UUID) async {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard searchID == id else { return }
        guard !query.isEmpty else {
            official = []
            failure = ""
            loading = false
            return
        }
        loading = true
        failure = ""
        defer {
            if searchID == id { loading = false }
        }
        do {
            let matches = try await OperatingSystemRepositorySearch.search(query: query)
            guard searchID == id else { return }
            try Task.checkCancellation()
            official = matches.items
            partial = matches.partial
        } catch {
            guard searchID == id else { return }
            official = []
            failure = Task.isCancelled ? "" : error.localizedDescription
        }
    }
}

private struct RegistryImageSourceRow: View {
    let source: RegistryImageSource

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(source.name)
                .font(.headline)
            if !source.detail.isEmpty {
                Text(source.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Label(source.reference, systemImage: "shippingbox")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 3)
    }
}
