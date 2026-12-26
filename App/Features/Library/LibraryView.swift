import SwiftUI
import QuickLook
import WebKit

struct LibraryView: View {
    @Environment(Workspace.self) private var workspace
    @State private var files: [URL] = []
    @State private var importing = false
    @State private var preview: URL?
    @State private var address = ""
    @State private var errorText = ""

    var body: some View {
        NavigationStack {
            List {
                NavigationLink { SystemsView() } label: {
                    Label("System images", systemImage: "externaldrive")
                }
                Section("Browser") {
                    TextField("https://", text: $address)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    if let url = URL(string: address), url.scheme == "https", url.host != nil {
                        NavigationLink("Open page") { ProfileBrowser(id: workspace.profile, url: url).navigationTitle(url.host ?? "") }
                    }
                }
                Section("On this device") {
                    ForEach(files, id: \.self) { file in
                        Button(file.lastPathComponent) { preview = file }
                            .swipeActions {
                                Button("Delete", role: .destructive) {
                                    do {
                                        try FileManager.default.removeItem(at: file)
                                        reload()
                                    } catch { errorText = error.localizedDescription }
                                }
                            }
                    }
                    Button("Import a copy", systemImage: "plus") { importing = true }
                    if !errorText.isEmpty { Text(errorText).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Library")
            .quickLookPreview($preview)
            .onAppear { reload() }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
                do {
                    let url = try result.get()
                    guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                    defer { url.stopAccessingSecurityScopedResource() }
                    try FileManager.default.copyItem(at: url, to: workspace.documents.appending(path: url.lastPathComponent))
                    reload()
                } catch { errorText = error.localizedDescription }
            }
        }
    }

    private func reload() {
        do {
            files = try FileManager.default.contentsOfDirectory(at: workspace.documents, includingPropertiesForKeys: nil)
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            errorText = ""
        } catch { errorText = error.localizedDescription }
    }
}
