import SwiftUI

struct ArchiveExport: View {
    let file: URL
    @State private var digest: String?
    @State private var calculating = false
    @State private var failure: String?

    static func supports(_ file: URL) -> Bool {
        let name = file.lastPathComponent.lowercased()
        return name.hasSuffix(".oci.tar") || name.hasSuffix(".img")
    }

    var body: some View {
        Section {
            ShareLink(item: file) { Label("Export image file", systemImage: "square.and.arrow.up") }
            if let digest {
                Text(verbatim: digest).font(.caption.monospaced()).textSelection(.enabled)
                ShareLink(item: digest) { Label("Share SHA-256", systemImage: "number") }
            } else if calculating {
                ProgressView("Calculating SHA-256")
                Button("Cancel", role: .cancel) { calculating = false }
            } else {
                Button("Calculate SHA-256") { calculating = true }
            }
            if let failure { Text(failure).foregroundStyle(.secondary) }
        } footer: {
            Text("Use the full file checksum when importing on another device. This differs from the registry manifest digest.")
        }
        .task(id: calculating) {
            guard calculating else { return }
            failure = nil
            do {
                let value = try await Self.checksum(file)
                try Task.checkCancellation()
                digest = value
            } catch {
                guard !Task.isCancelled else { return }
                failure = error.localizedDescription
            }
            calculating = false
        }
    }

    @concurrent private static func checksum(_ url: URL) async throws -> String {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        let initial = try url.resourceValues(forKeys: keys)
        guard initial.isRegularFile == true, initial.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
        let result = try await OCIImageArchiveDownloader.sha256(file: url)
        let fresh = try URL(fileURLWithPath: url.path).resourceValues(forKeys: keys)
        guard fresh.fileSize == initial.fileSize, fresh.contentModificationDate == initial.contentModificationDate,
              fresh.isSymbolicLink != true else { throw CocoaError(.fileReadUnknown) }
        return String(result.dropFirst("sha256:".count))
    }
}

struct SavedImages: View {
    @Environment(Workspace.self) private var workspace
    @State private var files: [URL] = []
    @State private var failure: String?

    var body: some View {
        List {
            if let failure { Text(failure) }
            else if files.isEmpty { ContentUnavailableView("No saved images", systemImage: "shippingbox") }
            ForEach(files, id: \.self) { file in
                NavigationLink {
                    Form {
                        Text(verbatim: file.lastPathComponent).textSelection(.enabled)
                        ArchiveExport(file: file)
                    }
                    .navigationTitle("Image file")
                } label: {
                    Label(file.lastPathComponent, systemImage: "archivebox")
                }
            }
        }
        .navigationTitle("Saved images")
        .task(id: workspace.filesRevision) {
            do {
                let entries = try FileManager.default.contentsOfDirectory(at: workspace.documents,
                    includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey], options: .skipsHiddenFiles)
                files = entries.filter { file in
                    guard ArchiveExport.supports(file),
                          let flags = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    else { return false }
                    return flags.isRegularFile == true && flags.isSymbolicLink != true
                }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
                failure = nil
            } catch { failure = error.localizedDescription }
        }
    }
}
