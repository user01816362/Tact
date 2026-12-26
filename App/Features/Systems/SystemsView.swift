import SwiftUI

struct SystemsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var search = "linux"
    @State private var official: [RegistryImageSource] = []
    @State private var loading = false
    @State private var failure = ""
    @State private var searchID = UUID()

    private var savedSources: [RegistryImageSource] { workspace.data.registrySources ?? [] }

    var body: some View {
        List {
            Section {
                if loading {
                    ProgressView("Searching official image repositories")
                } else if official.isEmpty {
                    ContentUnavailableView(
                        failure.isEmpty ? "No matching repositories" : "Search unavailable",
                        systemImage: "shippingbox",
                        description: Text(failure.isEmpty ? "Search by operating system or distribution." : failure)
                    )
                    .listRowBackground(Color.clear)
                } else {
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
            } footer: {
                Text("Names and descriptions come from Docker Hub’s official-image search. Results are provider-specific; Tact checks the selected image’s Linux ARM64 manifest before download.")
            }

            Section {
                if savedSources.isEmpty {
                    ContentUnavailableView(
                        "No added registries",
                        systemImage: "externaldrive",
                        description: Text("Add a registry and repository to browse its live version tags.")
                    )
                    .listRowBackground(Color.clear)
                } else {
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
            } footer: {
                Text("Choose the registry host and repository. Tact fetches available tags when you open a source.")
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
            loading = false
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
            failure = "Enter a search term to query official repositories."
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
            official = matches
            if matches.isEmpty { failure = "No official image repositories matched this search." }
        } catch {
            guard searchID == id else { return }
            official = []
            failure = error.localizedDescription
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

private struct RegistrySourceEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var registry: ImageRegistry = .dockerHub
    @State private var repository = ""
    @State private var name = ""

    let onSave: (RegistryImageSource) -> Void

    private var source: RegistryImageSource? {
        RegistryImageSource.create(registry: registry, repository: repository, name: name)
    }

    var body: some View {
        Form {
            Section("Registry") {
                Picker("Host", selection: $registry) {
                    Text("Docker Hub").tag(ImageRegistry.dockerHub)
                    Text("GitHub Container Registry").tag(ImageRegistry.ghcr)
                }
                .pickerStyle(.menu)
                TextField("Repository", text: $repository, prompt: Text("namespace/image"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                TextField("Display name (optional)", text: $name)
            }
            Section("Access") {
                Text("Only public HTTPS registry repositories are supported. Tact checks the selected Linux ARM64 image manifest before saving an archive.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Add registry source")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    guard let source else { return }
                    onSave(source)
                    dismiss()
                }
                .disabled(source == nil)
            }
        }
    }
}
