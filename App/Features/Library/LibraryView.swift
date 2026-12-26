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
                LibrarySystemsSection()
                LibraryBrowserSection(address: $address, profileID: workspace.profile)
                LibraryFilesSection(files: files, errorText: errorText, onPreview: { preview = $0 }, onDelete: remove)
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ProfileSwitcherButton()
                }
                ToolbarItem(placement: .topBarPinnedTrailing) {
                    Button("Import file", systemImage: "plus") {
                        importing = true
                    }
                }
                ToolbarOverflowMenu {
                    Button("Provider and model", systemImage: "cpu") {
                        workspace.presentation = .providerSettings
                    }
                }
            }
            .toolbarMinimizeBehavior(.onScrollDown, for: .navigationBar)
            .quickLookPreview($preview)
            .onAppear(perform: reload)
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
                do {
                    let url = try result.get()
                    guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                    defer { url.stopAccessingSecurityScopedResource() }
                    try FileManager.default.copyItem(
                        at: url,
                        to: workspace.documents.appending(path: url.lastPathComponent)
                    )
                    reload()
                } catch {
                    errorText = error.localizedDescription
                }
            }
        }
    }

    private func reload() {
        do {
            files = try FileManager.default.contentsOfDirectory(
                at: workspace.documents,
                includingPropertiesForKeys: nil
            ).sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            errorText = ""
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func remove(_ file: URL) {
        do {
            try FileManager.default.removeItem(at: file)
            reload()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct LibrarySystemsSection: View {
    var body: some View {
        Section("Systems") {
            NavigationLink {
                SystemsView()
            } label: {
                Label("System images", systemImage: "externaldrive")
            }
        }
    }
}

private struct LibraryBrowserSection: View {
    @Binding var address: String
    let profileID: UUID

    private var secureAddress: URL? {
        guard let url = URL(string: address), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    var body: some View {
        Section {
            TextField("HTTPS address", text: $address)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            if let secureAddress {
                NavigationLink {
                    ProfileBrowser(id: profileID, url: secureAddress)
                        .navigationTitle(secureAddress.host ?? "Browser")
                        .navigationBarTitleDisplayMode(.inline)
                } label: {
                    Label("Open page", systemImage: "safari")
                }
            }
        } header: {
            Text("Browser")
        } footer: {
            Text("This browser keeps site data in the active profile.")
        }
    }
}

private struct LibraryFilesSection: View {
    let files: [URL]
    let errorText: String
    let onPreview: (URL) -> Void
    let onDelete: (URL) -> Void

    var body: some View {
        Section {
            if files.isEmpty {
                ContentUnavailableView(
                    "No files in Library",
                    systemImage: "folder",
                    description: Text("Import a copy of a file to keep it in this profile.")
                )
                .listRowBackground(Color.clear)
            } else {
                ForEach(files, id: \.self) { file in
                    LibraryFileRow(file: file) {
                        onPreview(file)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            onDelete(file)
                        }
                    }
                }
            }
            if !errorText.isEmpty {
                Label(errorText, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("On this device")
        } footer: {
            Text("Files are stored inside the active profile.")
        }
    }
}

private struct LibraryFileRow: View {
    let file: URL
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            Label {
                Text(file.lastPathComponent)
                    .lineLimit(2)
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "doc")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
