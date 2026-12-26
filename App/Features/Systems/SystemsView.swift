import SwiftUI

struct SystemsView: View {
    @Environment(Workspace.self) private var workspace
    @State private var release: AlpineRelease?
    @State private var saved = false
    @State private var errorText = ""
    @State private var download: Task<Void, Never>?

    var body: some View {
        List {
            Section {
                if let release {
                    LabeledContent("Alpine Linux", value: release.version)
                    LabeledContent("Architecture", value: "ARM64")
                    LabeledContent("Download", value: Int64(release.size).formatted(.byteCount(style: .file)))
                    if saved {
                        LabeledContent {
                            Label("Verified in Library", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } label: {
                            Text("Status")
                        }
                        ShareLink(item: release.destination(in: workspace.documents))
                    } else if let download {
                        HStack {
                            ProgressView("Downloading system image")
                            Spacer()
                            Button("Cancel", role: .cancel) { download.cancel() }
                        }
                    } else {
                        Button("Download system image", systemImage: "arrow.down.circle") {
                            errorText = ""
                            download = Task {
                                defer { download = nil }
                                do {
                                    try await release.download(to: workspace.documents)
                                    saved = true
                                } catch {
                                    if !Task.isCancelled { errorText = error.localizedDescription }
                                }
                            }
                        }
                    }
                    DisclosureGroup("SHA-256") {
                        Text(verbatim: release.digest)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                } else if errorText.isEmpty {
                    ProgressView("Checking Alpine releases")
                }
                if !errorText.isEmpty {
                    Label(errorText, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                    Button("Check again", systemImage: "arrow.clockwise") {
                        Task { await check() }
                    }
                }
            } footer: {
                Text("The optional ARM64 archive is downloaded to this profile’s Library. A compatible runtime is needed to start it.")
            }
            SourceList()
        }
        .navigationTitle("System images")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarMinimizeBehavior(.onScrollDown, for: .navigationBar)
        .task { await check() }
        .onDisappear { download?.cancel() }
    }

    private func check() async {
        errorText = ""
        saved = false
        do {
            let latest = try await AlpineRelease.latest()
            release = latest
            if FileManager.default.fileExists(atPath: latest.destination(in: workspace.documents).path) {
                saved = try latest.verified(latest.destination(in: workspace.documents))
                if !saved { errorText = "The existing file differs. Remove it from Library before downloading again." }
            }
        } catch { errorText = error.localizedDescription }
    }
}
