import SwiftUI
import UniformTypeIdentifiers

struct TransferSettings: View {
    @Environment(Workspace.self) private var workspace
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: PreferencesFile?
    @State private var notice: String?

    var body: some View {
        Form {
            Section {
                Button("Export settings", systemImage: "square.and.arrow.up") { exporting = true }
                Button("Import settings", systemImage: "square.and.arrow.down") { importing = true }
            } footer: {
                Text("Includes voice, dictation language, cache preference and saved image sources. Source URLs may be private. Excludes accounts, passwords, access grants and chats.")
            }
            NavigationLink("Profile backups") { ProfileBackups() }
            if let pending {
                Section {
                    ForEach(pending.sources.indices, id: \.self) { index in
                        Text(verbatim: pending.sources[index].address).textSelection(.enabled)
                    }
                    ForEach(pending.registries.indices, id: \.self) { index in
                        Text(verbatim: pending.registries[index].reference)
                    }
                    Button("Apply settings and add sources") { apply(pending) }
                        .disabled(workspace.running != nil)
                    Button("Cancel", role: .cancel) { self.pending = nil }
                } footer: {
                    Text("Review the addresses. Existing sources stay in place. Identities with download permissions can use added sources.")
                }
            }
            if let notice { Text(notice) }
        }
        .navigationTitle("Transfer settings")
        .fileExporter(isPresented: $exporting, document: PreferencesFile(workspace.data),
                      contentType: .json, defaultFilename: "Tact") { result in
            if case .failure(let error) = result { notice = error.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            pending = nil
            notice = nil
            do {
                let url = try result.get()
                guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                defer { url.stopAccessingSecurityScopedResource() }
                let file = try FileHandle(forReadingFrom: url)
                defer { try? file.close() }
                pending = try PreferencesFile.decode(file.read(upToCount: 1_048_577) ?? Data())
            } catch { notice = error.localizedDescription }
        }
    }

    private func apply(_ file: PreferencesFile) {
        let original = workspace.data
        file.merge(into: &workspace.data)
        guard workspace.save() else { workspace.data = original; return }
        pending = nil
        notice = String(localized: "Settings imported.")
    }
}
