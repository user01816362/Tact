import SwiftUI

struct SystemImageSettingsView: View {
    @Environment(Workspace.self) private var workspace
    let source: RegistryImageSource

    @State private var versions: [RegistryVersion] = []
    @State private var selectedVersion = ""
    @State private var versionSearch = ""
    @State private var loading = false
    @State private var failure = ""
    @State private var status = ""
    @State private var downloadedFile: URL?
    @State private var downloadTask: Task<Void, Never>?

    var body: some View {
        List {
            Section("Source") {
                LabeledContent("Registry", value: source.reference)
                if !source.detail.isEmpty {
                    Text(source.detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                HStack(spacing: 10) {
                    TextField("Find a version", text: $versionSearch)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { Task { await loadVersions() } }
                    Button("Search versions", systemImage: "magnifyingglass") {
                        Task { await loadVersions() }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
                .disabled(loading || downloadTask != nil)

                if loading {
                    ProgressView("Loading registry tags")
                } else if versions.isEmpty {
                    ContentUnavailableView(
                        failure.isEmpty ? String(localized: "No versions loaded") : String(localized: "Versions unavailable"),
                        systemImage: "shippingbox",
                        description: Text(failure.isEmpty ? String(localized: "Refresh to fetch image tags.") : DisplayText.label(failure))
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Picker("Version", selection: $selectedVersion) {
                        ForEach(versions) { version in
                            Text(version.subtitle.isEmpty ? version.name : "\(version.name) · \(version.subtitle)")
                                .tag(version.name)
                        }
                    }
                    .pickerStyle(.menu)
                    .disabled(downloadTask != nil)
                    LabeledContent("Target platform", value: "Linux · ARM64")
                }
            } header: {
                Text("Available versions")
            } footer: {
                Text("Tact checks Linux ARM64 compatibility before saving the image.")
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
                    ShareLink(item: downloadedFile) {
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
            let found = try await RegistryVersionCatalog.fetch(for: source, search: versionSearch)
            guard !Task.isCancelled else { return }
            versions = found
            if !found.contains(where: { $0.name == selectedVersion }) {
                selectedVersion = found.first?.name ?? ""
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
