import SwiftUI

struct SourceList: View {
    @Environment(Workspace.self) private var workspace
    @State private var adding = false
    @State private var source = ImageSource()

    var body: some View {
        Section("My sources") {
            ForEach(workspace.data.sources ?? []) { item in
                NavigationLink(item.name) { SourceDetail(source: item) }
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            workspace.data.sources?.removeAll { $0.id == item.id }
                            workspace.save()
                        }
                    }
            }
            Button("Add source", systemImage: "plus") {
                source = ImageSource()
                adding = true
            }
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                Form {
                    Picker("Type", selection: $source.catalog) {
                        Text("Direct file").tag(false)
                        Text("JSON catalog").tag(true)
                    }.pickerStyle(.segmented)
                    TextField("Name", text: $source.name)
                    TextField("HTTPS URL", text: $source.address)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if !source.catalog {
                        TextField("SHA-256", text: $source.checksum)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                    } else {
                        Text("Use a JSON array with name, url and sha256 for each file. Only use sources you trust.")
                    }
                }
                .navigationTitle("Add source")
                .toolbar {
                    Button("Cancel") { adding = false }
                    Button("Save") {
                        workspace.data.sources = (workspace.data.sources ?? []) + [source]
                        workspace.save()
                        adding = false
                    }.disabled(!source.valid)
                }
            }
        }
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
            Text(source.address).font(.caption).textSelection(.enabled)
            ForEach(files) { file in
                VStack(alignment: .leading) {
                    Text(file.name).font(.headline)
                    Text(file.url.absoluteString).font(.caption).textSelection(.enabled)
                    Button("Download and verify", systemImage: "arrow.down.circle") {
                        status = "Downloading " + file.name
                        job = Task {
                            defer { job = nil }
                            do {
                                try await file.download(to: workspace.documents)
                                status = "Verified and saved to Library."
                            } catch { status = error.localizedDescription }
                        }
                    }.disabled(job != nil)
                }
            }
            if !status.isEmpty { Text(status) }
            if let job { Button("Cancel download") { job.cancel() } }
        }
        .navigationTitle(source.name)
        .task { await refresh() }
        .refreshable { await refresh() }
        .onDisappear { job?.cancel() }
    }

    private func refresh() async {
        guard job == nil else { return }
        status = "Checking source…"
        do {
            files = try await source.fetch()
            status = ""
        } catch { status = error.localizedDescription }
    }
}
