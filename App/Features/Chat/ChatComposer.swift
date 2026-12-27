import SwiftUI
import UniformTypeIdentifiers
import PDFKit

struct ChatComposer: View {
    @Environment(Workspace.self) private var workspace
    @State private var importing = false
    @Binding var text: String
    let conversationID: UUID?
    let agent: Agent
    let send: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if agent.access == .automatic && !agent.permittedTools.isEmpty {
                Label("Automatic tools", systemImage: "bolt.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            MessageBar(prompt: "Message \(agent.name)", text: $text, conversationID: conversationID, send: send) {
                Button("Add attachment", systemImage: "plus") { importing = true }
                    .accessibilityHint("Attach a text, source, JSON, or PDF file")
            }
        }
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
                } else {
                    content = try String(contentsOf: url, encoding: .utf8)
                }
                guard (1...64000).contains(content.utf8.count) else {
                    workspace.issue = "Choose a document with selectable text up to 64 KB."
                    return
                }
                text += "\n\n[\(url.lastPathComponent)]\n\(content)"
            } catch {
                workspace.issue = error.localizedDescription
            }
        }
    }
}
