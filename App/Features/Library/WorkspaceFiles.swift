import SwiftUI
import QuickLook

struct WorkspaceFiles: View {
    @Environment(Workspace.self) private var workspace
    let directory: URL
    let isAgent: Bool
    @State private var files: [URL] = []
    @State private var preview: URL?
    @State private var export: URL?
    private struct Source: Identifiable {
        let id: URL
        let text: String
    }
    @State private var editing: Source?
    @State private var errorText = ""

    var body: some View {
        Section {
            if !errorText.isEmpty {
                Label(DisplayText.label(errorText), systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            } else if files.isEmpty {
                Text(isAgent ? String(localized: "No files or saved memory") : String(localized: "Use + to create or import a file."))
                    .foregroundStyle(.secondary)
            }
            ForEach(files, id: \.self) { file in
                if file.hasDirectoryPath {
                    WorkspaceFolderRow(file: file, isAgent: isAgent)
                } else {
                    FileRow(file: file, isMemory: isAgent && file.lastPathComponent == "memory.md") {
                        if file.pathExtension.lowercased() == "swift" {
                            do {
                                editing = Source(id: file, text: try SwiftSource.read(file))
                                errorText = ""
                            } catch {
                                errorText = error.localizedDescription
                                preview = file
                            }
                        } else {
                            preview = file
                        }
                    }
                    .contextMenu {
                        if ArchiveExport.supports(file) {
                            Button("Image file", systemImage: "archivebox") { export = file }
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            do {
                                try FileManager.default.removeItem(at: file)
                                workspace.filesRevision += 1
                            } catch { errorText = error.localizedDescription }
                        }
                    }
                }
            }
            FolderActions(directory: directory, isAgent: isAgent)
        } header: {
            Text(isAgent ? String(localized: "Files and memory") : String(localized: "On this device"))
        }
        .sheet(item: $editing) { source in
            SwiftEditor(directory: directory, name: source.id.lastPathComponent, original: source.text)
        }
        .sheet(isPresented: Binding(get: { export != nil }, set: { if !$0 { export = nil } })) {
            if let export {
                NavigationStack { Form { ArchiveExport(file: export) }.navigationTitle("Image file") }
            }
        }
        .quickLookPreview($preview)
        .task(id: workspace.filesRevision) {
            do {
                files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey])
                    .filter { (try? $0.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false }
                    .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
                errorText = ""
            } catch CocoaError.fileReadNoSuchFile where isAgent {
                // An agent gets its folder on the first tool call.
                files = []
                errorText = ""
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}

private struct FileRow: View {
    let file: URL
    let isMemory: Bool
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onOpen) {
                Label(file.lastPathComponent, systemImage: isMemory ? "bookmark" : "doc")
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ShareLink(item: file) {
                Image(systemName: "square.and.arrow.up")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Share \(file.lastPathComponent)")
        }
    }
}
