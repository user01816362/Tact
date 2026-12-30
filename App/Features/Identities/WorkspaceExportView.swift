import SwiftUI
import UniformTypeIdentifiers

private struct WorkspaceZIP: FileDocument {
    static let readableContentTypes: [UTType] = [.zip]
    let bytes: Data
    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

struct WorkspaceExportView: View {
    @Environment(Workspace.self) private var workspace
    let owner: Identity
    @State private var memory = false
    @State private var preparing = false
    @State private var exporting = false
    @State private var document: WorkspaceZIP?
    @State private var failure: String?

    var body: some View {
        Form {
            Section {
                Toggle("Include saved memory", isOn: $memory)
                Button("Export ZIP") { preparing = true }
                if preparing { ProgressView() }
                if let failure { Text(verbatim: failure).foregroundStyle(.red) }
            } footer: {
                Text("Review files for secrets before sharing. Excludes hidden files, links, system images and chat history. Up to 512 files and 32 MiB.")
            }
            .disabled(preparing)
        }
        .navigationTitle("Export workspace")
        .task(id: preparing) {
            guard preparing, owner.resolve(in: workspace.data) != nil else { return }
            defer { preparing = false }
            failure = nil
            let root = workspace.folder(for: owner)
            do {
                let bytes = try await WorkspaceExport.build(root: root, includeMemory: memory)
                try Task.checkCancellation()
                guard root == workspace.folder(for: owner), owner.resolve(in: workspace.data) != nil else { return }
                document = WorkspaceZIP(bytes)
                exporting = true
            } catch CocoaError.fileNoSuchFile, CocoaError.fileReadNoSuchFile {
                failure = String(localized: "No files to export")
            } catch { if !Task.isCancelled { failure = error.localizedDescription } }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .zip, defaultFilename: "Workspace") { result in
            if case .failure(let error) = result { failure = error.localizedDescription }
            document = nil
        }
    }
}
