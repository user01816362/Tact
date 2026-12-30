import SwiftUI

struct ProfileBackups: View {
    @Environment(Workspace.self) private var workspace
    @Environment(Profiles.self) private var profiles
    @State private var copies: [URL] = []
    @State private var restoring: URL?
    @State private var busy = false
    @State private var failure: String?

    var body: some View {
        List {
            Section {
                Button("Create local backup") { perform(nil) }.disabled(!workspace.snapshotReady)
                if busy { ProgressView() }
                if !workspace.snapshotReady { Text("Finish active work, close connections and clear drafts first.") }
                if let failure { Text(verbatim: failure) }
            } footer: {
                Text("Includes chats, settings, files, attachments and local models on this device. Excludes Keychain, browser data and other profiles. Backups use device storage.")
            }
            Section("Backups") {
                ForEach(copies, id: \.self) { url in
                    Button {
                        restoring = url
                    } label: {
                        Text(Date(timeIntervalSince1970: Double(url.lastPathComponent) ?? 0), format: .dateTime.year().month().day().hour().minute().second())
                    }
                    .disabled(!workspace.snapshotReady)
                    .swipeActions(allowsFullSwipe: false) {
                        Button("Delete", role: .destructive) {
                            do { try FileManager.default.removeItem(at: url); reload() }
                            catch { failure = error.localizedDescription }
                        }
                    }
                }
            }
        }
        .disabled(busy)
        .navigationTitle("Profile backups")
        .onAppear { reload() }
        .confirmationDialog("Restore this profile?", isPresented: Binding(
            get: { restoring != nil }, set: { if !$0 { restoring = nil } }
        ), titleVisibility: .visible, presenting: restoring) { url in
            Button("Restore", role: .destructive) { perform(url) }
        } message: { _ in
            Text("The current profile will be backed up first. Restored tools and schedules stay disabled until reviewed. Existing credentials remain on this device.")
        }
    }

    private func reload() {
        let folder = ProfileSnapshot.directory(workspace.profile)
        copies = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
            .filter { Double($0.lastPathComponent) != nil }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private func perform(_ source: URL?) {
        guard !busy else { return }
        busy = true
        failure = nil
        Task {
            defer { busy = false; reload() }
            do {
                let snapshot = try workspace.snapshotData()
                let revision = workspace.filesRevision
                let copy = ProfileSnapshot.directory(workspace.profile).appending(path: String(Date().timeIntervalSince1970))
                let metadata = ProfileSnapshot.Metadata(profile: workspace.profile, name: workspace.noticeName)
                try await ProfileSnapshot.copy(root: workspace.root, documents: workspace.documents, archive: snapshot,
                                               destination: copy, metadata: metadata)
                guard profiles.active === workspace, (try? workspace.snapshotData()) == snapshot,
                      workspace.filesRevision == revision, workspace.noticeName == metadata.name else {
                    try? FileManager.default.removeItem(at: copy)
                    throw Provider.Failure.changed
                }
                if let source { try await profiles.restore(source, workspace: workspace, revision: revision, original: snapshot) }
            } catch { failure = error.localizedDescription }
        }
    }
}
