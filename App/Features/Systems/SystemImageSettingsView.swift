import SwiftUI

struct SystemImageSettingsView: View {
    @Environment(Workspace.self) private var workspace
    let source: RegistryImageSource

    @State private var versions: [RegistryVersion] = []
    @State private var selectedVersion = ""
    @State private var versionSearch = ""
    @State private var loading = false
    @State private var partial = false
    @State private var failure = ""
    @State private var status = ""
    @State private var downloadedFile: URL?
    @State private var downloadTask: Task<Void, Never>?

    var body: some View {
        List {
            Section("Source") {
                LabeledContent("Registry", value: source.reference)
                if workspace.data.registrySources?.contains(where: { $0.id == source.id }) != true {
                    Button("Save registry source", systemImage: "bookmark") {
                        let previous = workspace.data.registrySources
                        workspace.data.registrySources = (previous ?? []) + [source]
                        if !workspace.save() { workspace.data.registrySources = previous }
                    }
                }
                if !source.detail.isEmpty {
                    Text(source.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            ImageVersionPicker(versions: versions, selectedVersion: $selectedVersion, versionSearch: $versionSearch,
                               loading: loading, downloading: downloadTask != nil, failure: failure) {
                Task { await loadVersions() }
            }

            if partial { Text("Some results couldn’t load. Pull to refresh.") }
            if !loading && versions.contains(where: { $0.name == selectedVersion }) {
                NavigationLink {
                    RemoteLaunchView(source: source, tag: selectedVersion, installOnly: true)
                } label: {
                    Label("Install on server", systemImage: "arrow.down.to.line")
                }
                NavigationLink("Run on server") { RemoteLaunchView(source: source, tag: selectedVersion, installOnly: false) }
            }

            Section {
                if downloadTask != nil {
                    HStack {
                        ProgressView(status.isEmpty ? String(localized: "Preparing image") : DisplayText.label(status))
                        Spacer()
                        Button("Cancel", role: .cancel) {
                            downloadTask?.cancel()
                            status = "Canceling download"
                        }
                    }
                } else if let downloadedFile {
                    LabeledContent("Saved", value: downloadedFile.lastPathComponent)
                    NavigationLink {
                        Form { ArchiveExport(file: downloadedFile) }.navigationTitle("Image file")
                    } label: {
                        Label("Export OCI archive", systemImage: "square.and.arrow.up")
                    }
                } else {
                    Button("Download OCI archive", systemImage: "arrow.down.circle") {
                        startDownload()
                    }
                    .disabled(selectedVersion.isEmpty || loading)
                }
                if !failure.isEmpty, !versions.isEmpty {
                    Label(DisplayText.label(failure), systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                if !status.isEmpty, downloadTask == nil, downloadedFile == nil {
                    Label(DisplayText.label(status), systemImage: "xmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Image")
            } footer: {
                Text("The archive is stored in this profile’s Library. It needs a compatible Linux runtime on a separate host to run.")
            }
        }
        .navigationTitle(source.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        .onChange(of: selectedVersion) {
            downloadedFile = nil
            status = ""
            if !versions.isEmpty { failure = "" }
        }
        .task { await loadVersions() }
        .refreshable { await loadVersions() }
        .onDisappear { downloadTask?.cancel() }
    }

    private func loadVersions() async {
        guard !loading, downloadTask == nil else { return }
        loading = true
        failure = ""
        defer { loading = false }
        do {
            partial = false
            let result = try await RegistryVersionCatalog.fetch(for: source, search: versionSearch)
            guard !Task.isCancelled else { return }
            let found = result.items
            partial = result.partial
            versions = found
            if !found.contains(where: { $0.name == selectedVersion }) {
                selectedVersion = found.first(where: { $0.name == "latest" })?.name ?? found.first?.name ?? ""
            }
            if found.isEmpty { failure = "No matching tags were returned from this registry." }
        } catch {
            guard !Task.isCancelled else { return }
            versions = []
            selectedVersion = ""
            failure = error.localizedDescription
        }
    }

    private func startDownload() {
        guard !loading, !selectedVersion.isEmpty, downloadTask == nil else { return }
        let version = selectedVersion
        downloadedFile = nil
        failure = ""
        status = "Preparing image"
        downloadTask = Task {
            defer { downloadTask = nil }
            do {
                let result = try await OCIImageArchiveDownloader.shared.download(
                    distribution: source,
                    version: version,
                    to: workspace.documents,
                    progress: { status = $0 }
                )
                workspace.filesRevision += 1
                downloadedFile = result.file
                status = ""
            } catch {
                if Task.isCancelled {
                    status = "Download canceled"
                } else {
                    failure = error.localizedDescription
                    status = ""
                }
            }
        }
    }
}
