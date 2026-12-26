import SwiftUI

struct SourceList: View {
    @Environment(Workspace.self) private var workspace
    @State private var adding = false
    @State private var source = ImageSource()

    private var sources: [ImageSource] { workspace.data.sources ?? [] }

    var body: some View {
        Section {
            if sources.isEmpty {
                ContentUnavailableView(
                    "No custom sources",
                    systemImage: "shippingbox",
                    description: Text("Add a verified file URL or a JSON catalog you trust.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(sources) { item in
                    NavigationLink {
                        SourceDetail(source: item)
                    } label: {
                        SourceRow(source: item)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Remove", systemImage: "trash", role: .destructive) {
                            workspace.data.sources?.removeAll { $0.id == item.id }
                            workspace.save()
                        }
                    }
                }
            }
            Button("Add source", systemImage: "plus") {
                source = ImageSource()
                adding = true
            }
        } header: {
            Text("Custom sources")
        } footer: {
            Text("Downloads are checked against each file’s SHA-256 value before they are saved.")
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                Form {
                    Section("Source") {
                        Picker("Type", selection: $source.catalog) {
                            Text("Direct file").tag(false)
                            Text("JSON catalog").tag(true)
                        }
                        .pickerStyle(.segmented)
                        TextField("Name", text: $source.name)
                    }
                    Section("Address") {
                        TextField("HTTPS URL", text: $source.address)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    if !source.catalog {
                        Section("Verification") {
                            TextField("SHA-256", text: $source.checksum)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    } else {
                        Section("Catalog format") {
                            Text("Use a JSON array with name, url, and sha256 for each file. Only add catalogs you trust.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("Add source")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { adding = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            workspace.data.sources = sources + [source]
                            workspace.save()
                            adding = false
                        }
                        .disabled(!source.valid)
                    }
                }
            }
        }
    }
}

private struct SourceRow: View {
    let source: ImageSource

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(source.name)
                .font(.headline)
            Label(source.catalog ? "JSON catalog" : "Verified file", systemImage: source.catalog ? "list.bullet" : "doc")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}

private struct SourceDetail: View {
    @Environment(Workspace.self) private var workspace
    let source: ImageSource
    @State private var files: [SystemImage] = []
    @State private var status = ""
    @State private var job: Task<Void, Never>?

    var body: some View {
        List {
            Section("Source") {
                Text(source.address)
                    .font(.footnote)
                    .textSelection(.enabled)
            }

            Section("Available files") {
                if files.isEmpty && status.isEmpty {
                    ProgressView("Loading catalog")
                } else if files.isEmpty && job == nil {
                    ContentUnavailableView("No files available", systemImage: "shippingbox")
                        .listRowBackground(Color.clear)
                }
                ForEach(files) { file in
                    VStack(alignment: .leading, spacing: 7) {
                        Text(file.name)
                            .font(.headline)
                        Text(file.url.absoluteString)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        Button("Download and verify", systemImage: "arrow.down.circle") {
                            download(file)
                        }
                        .disabled(job != nil)
                    }
                    .padding(.vertical, 4)
                }
            }

            if !status.isEmpty {
                Section("Status") {
                    Label(
                        status,
                        systemImage: status.hasPrefix("Verified") ? "checkmark.circle" : "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(status.hasPrefix("Verified") ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                    if job != nil {
                        Button("Cancel download", systemImage: "xmark.circle", role: .cancel) {
                            job?.cancel()
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(source.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .refreshable { await refresh() }
        .onDisappear { job?.cancel() }
    }

    private func download(_ file: SystemImage) {
        status = "Downloading \(file.name)"
        job = Task {
            defer { job = nil }
            do {
                try await file.download(to: workspace.documents)
                status = "Verified and saved to Library."
            } catch {
                status = Task.isCancelled ? "Download canceled." : error.localizedDescription
            }
        }
    }

    private func refresh() async {
        guard job == nil else { return }
        status = ""
        do {
            files = try await source.fetch()
        } catch {
            status = error.localizedDescription
        }
    }
}
