import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct ChatComposer: View {
    @Environment(Workspace.self) private var workspace
    @State private var importing = false

    var body: some View {
        @Bindable var workspace = workspace
        VStack(spacing: 8) {
            HStack {
                Button { workspace.settings = true } label: {
                    Label(workspace.data.provider.model, systemImage: "chevron.up.chevron.down")
                        .lineLimit(1)
                }
                Spacer()
                if let agent = workspace.chat?.agent, let access = agent.access, access != .off {
                    Text(access.rawValue).foregroundStyle(access == .automatic ? Color.orange : Color.secondary)
                }
            }.font(.caption).padding(.horizontal, 8)
            HStack(alignment: .bottom, spacing: 8) {
                Button("Attach text or PDF", systemImage: "paperclip") { importing = true }
                    .labelStyle(.iconOnly).buttonStyle(.glass)
                TextField("Message", text: $workspace.draft, axis: .vertical)
                    .lineLimit(1...6).padding(.vertical, 10)
                if workspace.running != nil {
                    Button("Stop reply", systemImage: "stop.fill") { workspace.stop() }
                        .buttonStyle(.glassProminent).labelStyle(.iconOnly)
                } else {
                    Button("Send", systemImage: "arrow.up") { workspace.send() }
                        .buttonStyle(.glassProminent).labelStyle(.iconOnly)
                        .disabled(workspace.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(6)
            .background(.background, in: RoundedRectangle(cornerRadius: 26))
            .overlay { RoundedRectangle(cornerRadius: 26).stroke(.quaternary) }
        }
        .padding(.horizontal).padding(.vertical, 6)
        .background(.bar)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .sourceCode, .json, .pdf]) { result in
            do {
                let url = try result.get()
                guard url.startAccessingSecurityScopedResource() else { throw CocoaError(.fileReadNoPermission) }
                defer { url.stopAccessingSecurityScopedResource() }
                guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4_194_304 else {
                    workspace.issue = "Choose a file smaller than 4 MB."
                    return
                }
                let content: String
                if url.pathExtension.lowercased() == "pdf" {
                    content = PDFDocument(url: url)?.string ?? ""
                } else { content = try String(contentsOf: url, encoding: .utf8) }
                guard (1...64000).contains(content.utf8.count) else {
                    workspace.issue = "Choose a document with selectable text up to 64 KB."
                    return
                }
                workspace.draft += "\n\n[\(url.lastPathComponent)]\n\(content)"
            } catch { workspace.issue = error.localizedDescription }
        }
    }
}
