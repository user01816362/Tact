import SwiftUI
import UniformTypeIdentifiers

struct ImageImport: View {
    @Environment(Workspace.self) private var workspace
    @State private var choosing = false
    @State private var checksum = ""
    @State private var job: Task<Void, Never>?
    @State private var notice: String?

    var body: some View {
        Form {
            Section {
                TextField("SHA-256", text: $checksum)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if job == nil {
                    Button("Choose image archive") { choosing = true }
                        .disabled(checksum.wholeMatch(of: #/[A-Fa-f0-9]{64}/#) == nil)
                } else {
                    ProgressView("Verifying image")
                    Button("Cancel", role: .cancel) { job?.cancel() }
                }
                if let notice { Text(notice) }
            } footer: {
                Text("Use the SHA-256 of the complete file from a trusted source. The verified archive is saved in Library. Use Share there to export it.")
            }
        }
        .navigationTitle("Import system image")
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.data]) { result in
            notice = nil
            let digest = checksum.lowercased()
            job = Task {
                defer { job = nil }
                do {
                    try await Self.copy(result.get(), digest: digest, to: workspace.documents)
                    workspace.filesRevision += 1
                    notice = String(localized: "Verified and saved to Library.")
                } catch { notice = error.localizedDescription }
            }
        }
        .onDisappear { job?.cancel() }
    }

    @concurrent private static func copy(_ source: URL, digest: String, to directory: URL) async throws {
        guard source.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
        defer { source.stopAccessingSecurityScopedResource() }
        let metadata = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        let budget = try ImageTransfer(directory: directory, isolated: true)
        guard metadata.isRegularFile == true, metadata.isSymbolicLink != true,
              let size = metadata.fileSize, size > 0, size <= budget.limit else { throw CocoaError(.fileReadTooLarge) }
        let suffix = source.lastPathComponent.lowercased().hasSuffix(".oci.tar") ? ".oci.tar" : ".img"
        let destination = directory.appending(path: digest + suffix)
        let manager = FileManager.default
        guard !manager.fileExists(atPath: destination.path) else { throw CocoaError(.fileWriteFileExists) }
        let staging = manager.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? manager.removeItem(at: staging) }
        try manager.copyItem(at: source, to: staging)
        guard try await OCIImageArchiveDownloader.sha256(file: staging) == "sha256:" + digest else {
            throw OCIImageArchiveDownloader.DownloadError.digestMismatch
        }
        try Task.checkCancellation()
        try manager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: staging.path)
        try manager.moveItem(at: staging, to: destination)
    }
}
