import SwiftUI

struct SourceDetail: View {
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
                        DisplayText.label(status),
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
        status = String(localized: "Downloading \(file.name)")
        job = Task {
            defer { job = nil }
            do {
                try await file.download(to: workspace.documents)
                workspace.filesRevision += 1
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
